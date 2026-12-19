import SwiftUI
import MapKit
import SwiftData

/// Sheet to pin & save an exact GPS fishing spot (tap satellite map or grab live iPhone GPS).
struct AddSpotSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let locations: [FishingLocation]
    let defaultLocation: FishingLocation?
    let locationManager: LocationManager
    let syncService: DeviceSyncService

    @State private var name: String = ""
    @State private var selectedLocationID: UUID?
    @State private var terrain: SpotTerrainType = .fishCage
    @State private var depthNote: String = ""
    @State private var notes: String = ""
    @State private var isFavorite: Bool = true
    @State private var coordinate: CLLocationCoordinate2D
    @State private var showCoordinatePicker: Bool = false

    init(locations: [FishingLocation], defaultLocation: FishingLocation?, locationManager: LocationManager, syncService: DeviceSyncService) {
        self.locations = locations
        self.defaultLocation = defaultLocation
        self.locationManager = locationManager
        self.syncService = syncService
        let initial = defaultLocation?.coordinate ?? CLLocationCoordinate2D(latitude: 12.8685, longitude: 109.4152)
        _coordinate = State(initialValue: initial)
        _selectedLocationID = State(initialValue: defaultLocation?.id ?? locations.first?.id)
    }

    private var selectedLocation: FishingLocation? {
        locations.first { $0.id == selectedLocationID }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin điểm câu") {
                    TextField("Tên điểm câu (VD: Bè chú Tư Vũng Rô)", text: $name)

                    Picker("Khu vực", selection: $selectedLocationID) {
                        ForEach(locations) { loc in
                            Text(loc.name).tag(Optional(loc.id))
                        }
                    }
                    .onChange(of: selectedLocationID) { _, newID in
                        if let loc = locations.first(where: { $0.id == newID }) {
                            coordinate = loc.coordinate
                        }
                    }

                    Picker("Địa hình", selection: $terrain) {
                        ForEach(SpotTerrainType.allCases) { t in
                            Label(t.rawValue, systemImage: t.symbolName).tag(t)
                        }
                    }

                    TextField("Độ sâu tham khảo (VD: 10–14m)", text: $depthNote)
                    Toggle("Đánh dấu điểm yêu thích", isOn: $isFavorite)
                }

                Section("Tọa độ GPS chính xác") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(format: "%.5f°N, %.5f°E", coordinate.latitude, coordinate.longitude))
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            Text("Chạm bản đồ vệ tinh hoặc lấy GPS hiện tại")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Chọn trên bản đồ") {
                            showCoordinatePicker = true
                        }
                        .font(.subheadline.weight(.semibold))
                    }

                    Button {
                        Task {
                            if let gps = await locationManager.requestCurrentCoordinate() {
                                coordinate = gps
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "location.fill")
                            Text(locationManager.isLocating ? "Đang lấy GPS..." : "Ghim tọa độ GPS hiện tại")
                        }
                    }
                }

                Section("Ghi chú đặc điểm / mồi câu") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 90)
                }
            }
            .navigationTitle("Thêm điểm câu GPS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu điểm") {
                        saveSpot()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showCoordinatePicker) {
                SpotCoordinatePickerView(
                    coordinate: $coordinate,
                    locationManager: locationManager,
                    title: "Ghim tọa độ điểm câu"
                )
            }
        }
    }

    private func saveSpot() {
        let spot = FishingSpot(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            terrain: terrain,
            depthNote: depthNote.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            isFavorite: isFavorite,
            location: selectedLocation
        )
        modelContext.insert(spot)
        try? modelContext.save()
        syncService.notifyLocalDataChanged()
        dismiss()
    }
}

/// Sheet to add a new tracked bay/region alongside Vũng Rô & Đầm Môn.
struct AddLocationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let locationManager: LocationManager
    let syncService: DeviceSyncService
    var onCreated: (FishingLocation) -> Void

    @State private var name: String = ""
    @State private var province: String = ""
    @State private var summary: String = ""
    @State private var tideOffsetMinutes: Int = 0
    @State private var coordinate = CLLocationCoordinate2D(latitude: 12.2388, longitude: 109.1967)
    @State private var showPicker: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Địa điểm theo dõi mới") {
                    TextField("Tên vịnh / vùng biển (VD: Vĩnh Hy, Cam Ranh)", text: $name)
                    TextField("Tỉnh / Khu vực (VD: Ninh Thuận)", text: $province)
                    TextField("Mô tả ngắn", text: $summary)
                }

                Section("Tọa độ trung tâm") {
                    HStack {
                        Text(String(format: "%.4f°N, %.4f°E", coordinate.latitude, coordinate.longitude))
                            .font(.system(.subheadline, design: .monospaced))
                        Spacer()
                        Button("Chọn bản đồ") { showPicker = true }
                    }

                    Stepper("Chênh lệch giờ triều: \(tideOffsetMinutes >= 0 ? "+\(tideOffsetMinutes)" : "\(tideOffsetMinutes)") phút", value: $tideOffsetMinutes, in: -180...180, step: 5)
                }
            }
            .navigationTitle("Thêm khu vực theo dõi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Thêm") {
                        let loc = FishingLocation(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            province: province.isEmpty ? "Việt Nam" : province.trimmingCharacters(in: .whitespacesAndNewlines),
                            summary: summary,
                            latitude: coordinate.latitude,
                            longitude: coordinate.longitude,
                            tidePhaseOffsetMinutes: tideOffsetMinutes,
                            targetSpecies: ["Cá mú", "Cá hồng", "Cá dìa", "Cá chẽm"],
                            isDefault: false,
                            sortOrder: 99
                        )
                        modelContext.insert(loc)
                        try? modelContext.save()
                        syncService.notifyLocalDataChanged()
                        onCreated(loc)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showPicker) {
                SpotCoordinatePickerView(
                    coordinate: $coordinate,
                    locationManager: locationManager,
                    title: "Chọn tọa độ khu vực"
                )
            }
        }
    }
}
