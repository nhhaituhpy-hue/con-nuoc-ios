import SwiftUI
import MapKit
import UIKit

/// Interactive Satellite/Standard Map coordinate picker:
/// Tap anywhere on the bay/reef/fish cage to drop an exact GPS pin, or grab live GPS.
struct SpotCoordinatePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @Binding var coordinate: CLLocationCoordinate2D
    let locationManager: LocationManager
    let title: String

    @State private var draftCoordinate: CLLocationCoordinate2D
    @State private var cameraPosition: MapCameraPosition
    @State private var useSatellite: Bool = true
    @State private var latInput: String
    @State private var lonInput: String
    @State private var showManualEntry: Bool = false
    @State private var showLocationDeniedAlert: Bool = false

    init(coordinate: Binding<CLLocationCoordinate2D>, locationManager: LocationManager, title: String) {
        self._coordinate = coordinate
        self.locationManager = locationManager
        self.title = title
        let initial = coordinate.wrappedValue
        _draftCoordinate = State(initialValue: initial)
        _cameraPosition = State(initialValue: .region(
            MKCoordinateRegion(
                center: initial,
                span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
            )
        ))
        _latInput = State(initialValue: String(format: "%.6f", initial.latitude))
        _lonInput = State(initialValue: String(format: "%.6f", initial.longitude))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MapReader { proxy in
                    Map(position: $cameraPosition) {
                        UserAnnotation()
                        Annotation("Điểm câu đã chọn", coordinate: draftCoordinate) {
                            VStack(spacing: 2) {
                                Image(systemName: "mappin.circle.fill")
                                    .font(.system(size: 36))
                                    .foregroundStyle(AppTheme.primeGreenDeep)
                                    .background(Circle().fill(.white).padding(4))
                                    .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
                            }
                        }
                    }
                    .mapStyle(useSatellite ? .hybrid(elevation: .realistic) : .standard)
                    .onTapGesture { screenPoint in
                        if let tapped = proxy.convert(screenPoint, from: .local) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                draftCoordinate = tapped
                                latInput = String(format: "%.6f", tapped.latitude)
                                lonInput = String(format: "%.6f", tapped.longitude)
                            }
                        }
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                // Top Hint + Map Style Controls
                VStack {
                    HStack {
                        Text("Chạm bất kỳ vị trí nào trên bản đồ để ghim tọa độ")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .liquidGlassCapsule(interactive: false)

                        Spacer()

                        Button {
                            useSatellite.toggle()
                        } label: {
                            StatefulToggleSymbol(
                                isActive: useSatellite,
                                activeSymbol: "globe.asia.australia.fill",
                                inactiveSymbol: "map",
                                activeTint: AppTheme.primaryInk(for: scheme),
                                inactiveTint: AppTheme.primaryInk(for: scheme),
                                size: 16
                            )
                            .frame(width: 40, height: 40)
                            .liquidGlassCircle(interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                    Spacer()

                    // Bottom Coordinate Panel
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Tọa độ điểm câu")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                Text(String(format: "%.5f°N, %.5f°E", draftCoordinate.latitude, draftCoordinate.longitude))
                                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }
                            Spacer()

                            Button {
                                showManualEntry.toggle()
                            } label: {
                                Text(showManualEntry ? "Ẩn nhập tay" : "Nhập số")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(AppTheme.oceanBlue)
                            }
                        }

                        if showManualEntry {
                            HStack(spacing: 8) {
                                TextField("Vĩ độ (Lat)", text: $latInput)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                TextField("Kinh độ (Lon)", text: $lonInput)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                Button("Áp dụng") {
                                    if let lat = Double(latInput.replacingOccurrences(of: ",", with: ".")),
                                       let lon = Double(lonInput.replacingOccurrences(of: ",", with: ".")),
                                       (-90...90).contains(lat), (-180...180).contains(lon) {
                                        let next = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                                        draftCoordinate = next
                                        cameraPosition = .region(MKCoordinateRegion(
                                            center: next,
                                            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                                        ))
                                    }
                                }
                                .font(.system(size: 12, weight: .bold))
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task {
                                    if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
                                        showLocationDeniedAlert = true
                                        return
                                    }
                                    if let gps = await locationManager.requestCurrentCoordinate() {
                                        draftCoordinate = gps
                                        latInput = String(format: "%.6f", gps.latitude)
                                        lonInput = String(format: "%.6f", gps.longitude)
                                        withAnimation {
                                            cameraPosition = .region(MKCoordinateRegion(
                                                center: gps,
                                                span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                                            ))
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    StatefulGPSIcon(isLocating: locationManager.isLocating, size: 14, tint: AppTheme.oceanBlue)
                                    Text(locationManager.isLocating ? "Đang tìm..." : "GPS hiện tại")
                                }
                                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                            }
                            .buttonStyle(.plain)

                            Button {
                                coordinate = draftCoordinate
                                dismiss()
                            } label: {
                                Label("Xác nhận tọa độ", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Capsule().fill(AppTheme.obsidian))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .bentoGlassCard(cornerRadius: 26, elevated: true)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
            }
            .alert("Chưa cấp quyền Định vị GPS", isPresented: $showLocationDeniedAlert) {
                Button("Để sau", role: .cancel) {}
                Button("Mở Cài đặt") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } message: {
                Text("Bạn có thể bật quyền Định vị trong Cài đặt hoặc chạm trực tiếp lên bản đồ để ghim tọa độ.")
            }
        }
    }
}
