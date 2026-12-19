import SwiftUI
import MapKit
import UIKit
import SwiftData

/// Interactive Satellite / Standard Map for Vũng Rô, Đầm Môn, user-pinned GPS spots, and logged trip locations.
struct SpotsMapView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.modelContext) private var modelContext

    let locations: [FishingLocation]
    @Binding var selectedLocation: FishingLocation?
    let spots: [FishingSpot]
    let trips: [FishingTrip]
    let locationManager: LocationManager
    let syncService: DeviceSyncService

    var onCreateTripAtSpot: (FishingSpot) -> Void
    var onSelectTrip: (FishingTrip) -> Void

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 12.8685, longitude: 109.4152),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
    )
    @State private var useSatellite: Bool = true
    @State private var selectedSpot: FishingSpot? = nil
    @State private var showAddSpotSheet: Bool = false
    @State private var showAddLocationSheet: Bool = false
    @State private var showLocationDeniedAlert: Bool = false

    var body: some View {
        ZStack {
            Map(position: $cameraPosition) {
                UserAnnotation()

                // Saved Fishing Spots
                ForEach(spots) { spot in
                    Annotation(spot.name, coordinate: spot.coordinate) {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedSpot = spot
                            }
                        } label: {
                            VStack(spacing: 2) {
                                ZStack {
                                    Circle()
                                        .fill(selectedSpot?.id == spot.id ? AppTheme.obsidian : (spot.isFavorite ? AppTheme.primeGreenDeep : AppTheme.oceanBlue))
                                        .frame(width: 40, height: 40)
                                        .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
                                    ChromeIconView(icon: spot.terrain.chromeIcon, size: 22, motion: selectedSpot?.id == spot.id ? .float : .none)
                                }
                                .overlay(
                                    Circle().strokeBorder(Color.white, lineWidth: 2)
                                )
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Past Trip GPS Coordinates (with distinct fish badge)
                ForEach(trips) { trip in
                    Annotation(trip.title, coordinate: trip.coordinate) {
                        Button {
                            onSelectTrip(trip)
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(AppTheme.midAmber)
                                    .frame(width: 32, height: 32)
                                ChromeIconView(icon: .fish, size: 18, motion: .none)
                            }
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                            .shadow(color: .black.opacity(0.22), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(useSatellite ? .hybrid(elevation: .realistic) : .standard(elevation: .realistic))
            .ignoresSafeArea(edges: .top)
            .onTapGesture {
                if selectedSpot != nil {
                    withAnimation { selectedSpot = nil }
                }
            }

            // Floating Top Liquid Glass Controls
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LiquidGlassGroup(spacing: 8) {
                            HStack(spacing: 8) {
                                ForEach(locations) { loc in
                                    let isActive = selectedLocation?.id == loc.id
                                    Button {
                                        selectedLocation = loc
                                        focus(on: loc.coordinate, span: 0.06)
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "location.fill")
                                                .font(.system(size: 10, weight: .bold))
                                            Text(loc.name)
                                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        }
                                        .foregroundStyle(isActive ? .white : AppTheme.primaryInk(for: scheme))
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 9)
                                        .liquidGlassCapsule(
                                            tint: isActive ? AppTheme.obsidian : nil,
                                            interactive: true,
                                            isDarkDock: isActive
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }

                                Button {
                                    showAddLocationSheet = true
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        .frame(width: 36, height: 36)
                                        .liquidGlassCircle(interactive: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    LiquidGlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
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

                            Button {
                                showAddSpotSheet = true
                            } label: {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 40, height: 40)
                                    .liquidGlassCircle(tint: AppTheme.primeGreenDeep, interactive: true)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                Spacer()

                // Right-side My GPS button
                HStack {
                    Spacer()
                    Button {
                        Task {
                            if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
                                showLocationDeniedAlert = true
                                return
                            }
                            if let coord = await locationManager.requestCurrentCoordinate() {
                                focus(on: coord, span: 0.02)
                            }
                        }
                    } label: {
                        StatefulGPSIcon(isLocating: locationManager.isLocating, size: 16)
                            .frame(width: 44, height: 44)
                            .liquidGlassCircle(interactive: true)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                // Selected Spot Floating Card OR Quick Spot Carousel
                if let spot = selectedSpot {
                    selectedSpotCard(spot)
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    quickSpotStrip
                }
            }
            .padding(.bottom, 92)
        }
        .onAppear {
            if let loc = selectedLocation ?? locations.first {
                focus(on: loc.coordinate, span: 0.075)
            }
        }
        .sheet(isPresented: $showAddSpotSheet) {
            AddSpotSheet(
                locations: locations,
                defaultLocation: selectedLocation ?? locations.first,
                locationManager: locationManager,
                syncService: syncService
            )
            .presentationCornerRadius(30)
        }
        .sheet(isPresented: $showAddLocationSheet) {
            AddLocationSheet(locationManager: locationManager, syncService: syncService) { created in
                selectedLocation = created
                focus(on: created.coordinate, span: 0.07)
            }
            .presentationCornerRadius(30)
        }
        .alert("Chưa cấp quyền Định vị GPS", isPresented: $showLocationDeniedAlert) {
            Button("Để sau", role: .cancel) {}
            Button("Mở Cài đặt") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        } message: {
            Text("Vui lòng bật quyền Định vị cho Fishing trong Cài đặt để xem vị trí của bạn trên bản đồ.")
        }
    }

    private var quickSpotStrip: some View {
        let filteredSpots = spots.filter { spot in
            guard let loc = selectedLocation else { return true }
            return spot.location?.id == loc.id || spot.location == nil
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(filteredSpots) { spot in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedSpot = spot
                        }
                        focus(on: spot.coordinate, span: 0.025)
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill((spot.isFavorite ? AppTheme.primeGreenDeep : AppTheme.oceanBlue).opacity(0.18))
                                    .frame(width: 38, height: 38)
                                ChromeIconView(icon: spot.terrain.chromeIcon, size: 22, motion: .none)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(spot.name)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    .lineLimit(1)
                                Text("\(spot.terrain.rawValue) • \(spot.depthNote.isEmpty ? spot.formattedCoordinates : spot.depthNote)")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .bentoGlassCard(cornerRadius: 20, elevated: true)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func selectedSpotCard(_ spot: FishingSpot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(spot.name)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        if spot.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.midAmber)
                        }
                    }
                    Text("\(spot.terrain.rawValue) • \(spot.formattedCoordinates)")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }

                Spacer()

                Button {
                    spot.isFavorite.toggle()
                    spot.updatedAt = Date()
                    try? modelContext.save()
                    syncService.notifyLocalDataChanged()
                } label: {
                    StatefulToggleSymbol(
                        isActive: spot.isFavorite,
                        activeSymbol: "star.fill",
                        inactiveSymbol: "star",
                        activeTint: AppTheme.midAmber,
                        inactiveTint: AppTheme.secondaryInk(for: scheme),
                        size: 15.5,
                        bounceOnActivate: true
                    )
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation { selectedSpot = nil }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)
            }

            if !spot.notes.isEmpty {
                Text(spot.notes)
                    .font(.system(size: 12.5))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.86))
                    .lineLimit(3)
            }

            HStack(spacing: 10) {
                Button {
                    openInAppleMaps(spot: spot)
                } label: {
                    Label("Chỉ đường", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)

                Button {
                    onCreateTripAtSpot(spot)
                } label: {
                    Label("Ghi chuyến câu", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(AppTheme.obsidian))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    private func focus(on coordinate: CLLocationCoordinate2D, span: Double) {
        withAnimation(.easeInOut(duration: 0.45)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
                )
            )
        }
    }

    private func openInAppleMaps(spot: FishingSpot) {
        let placemark = MKPlacemark(coordinate: spot.coordinate)
        let item = MKMapItem(placemark: placemark)
        item.name = spot.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}
