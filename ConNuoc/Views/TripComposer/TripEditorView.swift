import SwiftUI
import SwiftData
import PhotosUI
import MapKit
import UIKit
import AVFoundation

/// Staged new photo waiting to be saved to local storage when user saves the trip.
private struct PendingCatchPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
    var species: String = ""
    var caption: String = ""
}

/// Complete Create / Edit Fishing Trip screen:
/// - Departure & Return times + automatic Lunar & Con Nước preview
/// - Live Open-Meteo Weather Forecast card for the exact planned fishing day & trip hours
/// - Tracked region (Vũng Rô / Đầm Môn) + Exact GPS pin picker + option to save permanent spot
/// - Detailed description, bait, water clarity, species chips, catch count & total weight
/// - Native Camera capture & PhotosPicker multi-select saved locally inside the app
struct TripEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var scheme

    let locations: [FishingLocation]
    let weatherService: MarineWeatherService
    let locationManager: LocationManager
    let syncService: DeviceSyncService

    let editingTrip: FishingTrip?
    let initialDate: Date
    let initialLocation: FishingLocation?
    let initialSpot: FishingSpot?

    @State private var title: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var selectedLocationID: UUID?
    @State private var selectedSpotID: UUID?
    @State private var spotName: String
    @State private var coordinate: CLLocationCoordinate2D
    @State private var miniMapPosition: MapCameraPosition
    @State private var saveAsNewSpot: Bool = false
    @State private var newSpotTerrain: SpotTerrainType = .fishCage

    @State private var notes: String
    @State private var baitUsed: String
    @State private var selectedSpecies: Set<String>
    @State private var customSpeciesInput: String = ""
    @State private var catchCount: Int
    @State private var totalWeightText: String
    @State private var rating: Int
    @State private var waterClarity: WaterClarity

    @State private var existingPhotos: [CatchPhoto]
    @State private var removedExistingPhotos: [CatchPhoto] = []
    @State private var pendingPhotos: [PendingCatchPhoto] = []
    @State private var pickerItems: [PhotosPickerItem] = []

    @State private var showCamera: Bool = false
    @State private var showCoordinatePicker: Bool = false
    @State private var showCameraUnavailableAlert: Bool = false
    @State private var showCameraDeniedAlert: Bool = false
    @State private var showLocationDeniedAlert: Bool = false

    private let commonSpecies = [
        "Cá dìa", "Cá mú", "Cá hồng", "Cá bớp", "Cá chẽm",
        "Cá dò", "Cá nâu", "Cá hanh", "Cá hường", "Mực lá"
    ]

    init(
        locations: [FishingLocation],
        weatherService: MarineWeatherService,
        locationManager: LocationManager,
        syncService: DeviceSyncService,
        editingTrip: FishingTrip? = nil,
        initialDate: Date = Date(),
        initialLocation: FishingLocation? = nil,
        initialSpot: FishingSpot? = nil
    ) {
        self.locations = locations
        self.weatherService = weatherService
        self.locationManager = locationManager
        self.syncService = syncService
        self.editingTrip = editingTrip
        self.initialDate = initialDate
        self.initialLocation = initialLocation
        self.initialSpot = initialSpot

        let cal = VietnameseLunarCalendar.vietnamCalendar
        if let trip = editingTrip {
            _title = State(initialValue: trip.title)
            _startDate = State(initialValue: trip.startDate)
            _endDate = State(initialValue: trip.endDate)
            _selectedLocationID = State(initialValue: trip.location?.id ?? locations.first(where: { $0.name == trip.locationName })?.id)
            _selectedSpotID = State(initialValue: trip.spot?.id)
            _spotName = State(initialValue: trip.spotName)
            _coordinate = State(initialValue: trip.coordinate)
            _miniMapPosition = State(initialValue: .region(MKCoordinateRegion(
                center: trip.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
            )))
            _notes = State(initialValue: trip.notes)
            _baitUsed = State(initialValue: trip.baitUsed)
            _selectedSpecies = State(initialValue: Set(trip.species))
            _catchCount = State(initialValue: trip.catchCount)
            _totalWeightText = State(initialValue: trip.totalWeightKg > 0 ? String(format: "%.1f", trip.totalWeightKg) : "")
            _rating = State(initialValue: trip.rating)
            _waterClarity = State(initialValue: trip.waterClarity)
            _existingPhotos = State(initialValue: trip.sortedPhotos)
        } else {
            let loc = initialSpot?.location ?? initialLocation ?? locations.first
            let defaultStart = cal.date(bySettingHour: 5, minute: 30, second: 0, of: initialDate) ?? initialDate
            let defaultEnd = cal.date(bySettingHour: 11, minute: 30, second: 0, of: initialDate) ?? defaultStart.addingTimeInterval(6 * 3600)

            let defaultTitle: String = {
                if let sp = initialSpot { return "Câu cá \(sp.name)" }
                if let l = loc { return "Chuyến câu \(l.name)" }
                return "Chuyến đi câu mới"
            }()

            _title = State(initialValue: defaultTitle)
            _startDate = State(initialValue: defaultStart)
            _endDate = State(initialValue: defaultEnd)
            _selectedLocationID = State(initialValue: loc?.id)
            _selectedSpotID = State(initialValue: initialSpot?.id)
            let startCoord = initialSpot?.coordinate ?? loc?.coordinate ?? CLLocationCoordinate2D(latitude: 12.8685, longitude: 109.4152)
            _spotName = State(initialValue: initialSpot?.name ?? "")
            _coordinate = State(initialValue: startCoord)
            _miniMapPosition = State(initialValue: .region(MKCoordinateRegion(
                center: startCoord,
                span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
            )))
            _notes = State(initialValue: "")
            _baitUsed = State(initialValue: "")
            _selectedSpecies = State(initialValue: [])
            _catchCount = State(initialValue: 0)
            _totalWeightText = State(initialValue: "")
            _rating = State(initialValue: 4)
            _waterClarity = State(initialValue: .crystal)
            _existingPhotos = State(initialValue: [])
        }
    }

    private var activeLocation: FishingLocation? {
        locations.first { $0.id == selectedLocationID } ?? locations.first
    }

    private var availableSpots: [FishingSpot] {
        activeLocation?.spotList.sorted { $0.name < $1.name } ?? []
    }

    private var plannedLunarDate: LunarDate {
        VietnameseLunarCalendar.lunarDate(from: startDate)
    }

    private var plannedTideCycle: TideCycleCategory {
        TideCalculator.cycleCategory(for: plannedLunarDate.day)
    }

    private var weatherBundle: MarineWeatherBundle? {
        guard let loc = activeLocation else { return nil }
        return weatherService.cachedBundle(latitude: loc.latitude, longitude: loc.longitude)
    }

    private var plannedDayWeather: DailyWeatherForecast? {
        weatherBundle?.forecast(for: startDate)
    }

    private var tripWindowHours: (startHour: Int, endHour: Int) {
        let cal = VietnameseLunarCalendar.vietnamCalendar
        let s = cal.component(.hour, from: startDate)
        let e = max(s, cal.component(.hour, from: endDate))
        return (s, e)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientOceanBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // 1. Title & Departure / Return Schedule
                        scheduleCard

                        // 2. Live Weather Forecast for Planned Fishing Day & Trip Hours
                        PlannedDayWeatherCard(
                            date: startDate,
                            locationName: activeLocation?.name ?? "Vũng Rô",
                            dailyForecast: plannedDayWeather,
                            isLoading: activeLocation.map { weatherService.isLoading(latitude: $0.latitude, longitude: $0.longitude) } ?? false,
                            isOffline: weatherService.isOfflineFallback,
                            highlightWindow: tripWindowHours,
                            onRefresh: {
                                refreshPlannedWeather()
                            }
                        )

                        // 3. Location & Exact GPS Pin Section
                        locationAndGpsCard

                        // 4. Catch Results & Photos (In-App Camera + Library)
                        catchPhotosCard

                        // 5. Catch Stats & Detailed Notes
                        catchDetailsAndNotesCard
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle(editingTrip == nil ? "Tạo chuyến đi câu" : "Chỉnh sửa chuyến câu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveTrip()
                    }
                    .fontWeight(.bold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task {
                refreshPlannedWeather()
            }
            .onChange(of: selectedLocationID) { _, _ in
                refreshPlannedWeather()
            }
            .onChange(of: pickerItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    var loadedData: [Data] = []
                    for item in newItems {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            loadedData.append(data)
                        }
                    }
                    await MainActor.run {
                        for data in loadedData {
                            if let uiImage = UIImage(data: data) {
                                pendingPhotos.append(PendingCatchPhoto(image: uiImage))
                            }
                        }
                        pickerItems.removeAll()
                    }
                }
            }
            .sheet(isPresented: $showCoordinatePicker) {
                SpotCoordinatePickerView(
                    coordinate: $coordinate,
                    locationManager: locationManager,
                    title: "Ghim tọa độ điểm câu"
                )
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView { captured in
                    pendingPhotos.append(PendingCatchPhoto(image: captured))
                }
                .ignoresSafeArea()
            }
            .alert("Thiết bị không hỗ trợ Camera", isPresented: $showCameraUnavailableAlert) {
                Button("Đã hiểu", role: .cancel) {}
            } message: {
                Text("Thiết bị này không có camera khả dụng — bạn vẫn có thể chọn ảnh từ thư viện ảnh.")
            }
            .alert("Chưa cấp quyền Camera", isPresented: $showCameraDeniedAlert) {
                Button("Để sau", role: .cancel) {}
                Button("Mở Cài đặt") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } message: {
                Text("Vui lòng bật quyền Camera cho Fishing trong Cài đặt để chụp ảnh thành quả câu cá.")
            }
            .alert("Chưa cấp quyền Định vị GPS", isPresented: $showLocationDeniedAlert) {
                Button("Để sau", role: .cancel) {}
                Button("Mở Cài đặt") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } message: {
                Text("Bạn có thể bật quyền Định vị trong Cài đặt hoặc chạm trực tiếp lên bản đồ vệ tinh để ghim tọa độ.")
            }
        }
    }

    // MARK: - Section 1: Schedule & Lunar/Tide Snapshot

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(chrome: .calendarClock, title: "Lịch trình chuyến đi")

            TextField("Tên chuyến câu (VD: Câu bè Vũng Rô sáng sớm)", text: $title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppTheme.subtleBentoSurface(for: scheme))
                )

            DatePicker("Thời gian đi", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 14, weight: .medium))
                .onChange(of: startDate) { _, newStart in
                    if endDate < newStart {
                        endDate = newStart.addingTimeInterval(4 * 3600)
                    }
                }

            DatePicker("Thời gian về", selection: $endDate, in: startDate..., displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 14, weight: .medium))

            // Automatic Lunar + Con Nước Preview Badge (Live SMIL Meteocon Moon)
            HStack(spacing: 8) {
                AnimatedMeteoconView(icon: plannedLunarDate.meteoconMoon, size: 28, liveAnimated: true)
                Text("\(plannedLunarDate.fullVietnameseString) • \(plannedTideCycle.rawValue)")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                Spacer()
                Text(plannedTideCycle.shortBadge)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(plannedTideCycle == .springStrong ? AppTheme.obsidian : .white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(AppTheme.dotColor(for: plannedTideCycle)))
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.color(for: plannedTideCycle).opacity(0.11))
            )
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    // MARK: - Section 3: Location & Exact GPS Coordinate Pinning

    private var locationAndGpsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(chrome: .mapPinned, title: "Địa điểm & Tọa độ GPS điểm câu")

            // Quick Region Switcher Chips (Vũng Rô, Đầm Môn, ...)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(locations) { loc in
                        let selected = selectedLocationID == loc.id
                        Button {
                            selectedLocationID = loc.id
                            selectedSpotID = nil
                            coordinate = loc.coordinate
                            if editingTrip == nil && (title.hasPrefix("Chuyến câu") || title.hasPrefix("Câu cá")) {
                                title = "Chuyến câu \(loc.name)"
                            }
                        } label: {
                            Text(loc.name)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(selected ? .white : AppTheme.primaryInk(for: scheme))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(selected ? AppTheme.obsidian : AppTheme.subtleBentoSurface(for: scheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Optional Preset Spots in this Bay
            if !availableSpots.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(availableSpots) { sp in
                            let chosen = selectedSpotID == sp.id
                            Button {
                                selectedSpotID = sp.id
                                spotName = sp.name
                                coordinate = sp.coordinate
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: sp.terrain.symbolName)
                                        .font(.system(size: 10))
                                    Text(sp.name)
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                }
                                .foregroundStyle(chosen ? .white : AppTheme.primaryInk(for: scheme))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(chosen ? AppTheme.oceanBlue : AppTheme.subtleBentoSurface(for: scheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            TextField("Tên điểm câu cụ thể (VD: Bè số 3, Góc ghềnh đá đông)", text: $spotName)
                .font(.system(size: 14, weight: .medium))
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppTheme.subtleBentoSurface(for: scheme))
                )

            // Live Mini Satellite Preview + Pin Controls
            Map(position: $miniMapPosition) {
                Marker(spotName.isEmpty ? (activeLocation?.name ?? "Điểm câu") : spotName, coordinate: coordinate)
                    .tint(AppTheme.primeGreenDeep)
            }
            .mapStyle(.hybrid)
            .frame(height: 140)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .onTapGesture { showCoordinatePicker = true }
            .onChange(of: coordinate.latitude) { _, _ in
                syncMiniMapCamera()
            }
            .onChange(of: coordinate.longitude) { _, _ in
                syncMiniMapCamera()
            }

            HStack(spacing: 8) {
                Text(String(format: "%.5f°N, %.5f°E", coordinate.latitude, coordinate.longitude))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                Spacer()
            }

            HStack(spacing: 10) {
                Button {
                    showCoordinatePicker = true
                } label: {
                    Label("Ghim bản đồ", systemImage: "map.fill")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
                            showLocationDeniedAlert = true
                            return
                        }
                        if let gps = await locationManager.requestCurrentCoordinate() {
                            coordinate = gps
                            selectedSpotID = nil
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        StatefulGPSIcon(isLocating: locationManager.isLocating, size: 14, tint: .white)
                        Text(locationManager.isLocating ? "Đang định vị..." : "Lấy GPS hiện tại")
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(AppTheme.oceanBlue))
                }
                .buttonStyle(.plain)
            }

            if selectedSpotID == nil {
                Toggle("Lưu tọa độ này vào danh sách Điểm câu", isOn: $saveAsNewSpot)
                    .font(.system(size: 13.5, weight: .medium))

                if saveAsNewSpot {
                    Picker("Địa hình điểm câu", selection: $newSpotTerrain) {
                        ForEach(SpotTerrainType.allCases) { t in
                            Label(t.rawValue, systemImage: t.symbolName).tag(t)
                        }
                    }
                    .font(.system(size: 13.5))
                }
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    // MARK: - Section 4: In-App Camera & Catch Photo Gallery

    private var catchPhotosCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(chrome: .cameraPlus, title: "Hình ảnh thành quả câu")

            Text("Chụp ảnh cá trực tiếp hoặc chọn từ máy — ảnh được lưu riêng ngay trong ứng dụng.")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))

            HStack(spacing: 10) {
                Button {
                    handleCameraTap()
                } label: {
                    Label("Chụp ảnh ngay", systemImage: "camera.shutter.button.fill")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(AppTheme.obsidian))
                }
                .buttonStyle(.plain)

                PhotosPicker(selection: $pickerItems, maxSelectionCount: 10, matching: .images) {
                    Label("Thư viện ảnh", systemImage: "photo.on.rectangle.angled")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
            }

            // Preview Saved & Pending Photos
            if !existingPhotos.isEmpty || !pendingPhotos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(existingPhotos) { photo in
                            ZStack(alignment: .topTrailing) {
                                if let img = PhotoStorageService.shared.loadThumbnail(for: photo) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 96, height: 96)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                }

                                Button {
                                    existingPhotos.removeAll { $0.id == photo.id }
                                    removedExistingPhotos.append(photo)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(.white, AppTheme.coralRed)
                                }
                                .offset(x: 4, y: -4)
                            }
                            .padding(.top, 4)
                            .padding(.trailing, 4)
                        }

                        ForEach($pendingPhotos) { $pending in
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: pending.image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 96, height: 96)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                    Button {
                                        let idToRemove = pending.id
                                        pendingPhotos.removeAll { $0.id == idToRemove }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 20))
                                            .foregroundStyle(.white, AppTheme.coralRed)
                                    }
                                    .offset(x: 4, y: -4)
                                }
                                .padding(.top, 4)
                                .padding(.trailing, 4)

                                TextField("Ghi chú ảnh", text: $pending.caption)
                                    .font(.system(size: 10.5))
                                    .multilineTextAlignment(.center)
                                    .frame(width: 96)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(AppTheme.subtleBentoSurface(for: scheme))
                                    )
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    // MARK: - Section 5: Catch Summary, Species, Bait & Notes

    private var catchDetailsAndNotesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(chrome: .fish, title: "Kết quả câu & Mô tả chi tiết")

            // Catch Count & Total Weight
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Số lượng cá")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    Stepper("\(catchCount) con", value: $catchCount, in: 0...500)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(AppTheme.subtleBentoSurface(for: scheme)))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Tổng nặng (kg)")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    TextField("VD: 3.5", text: $totalWeightText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                .frame(width: 115)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(AppTheme.subtleBentoSurface(for: scheme)))
            }

            // Species Chips
            VStack(alignment: .leading, spacing: 8) {
                Text("Các loài cá câu được")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))

                let allSpeciesChips = Array(Set(commonSpecies).union(selectedSpecies)).sorted()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 7)], spacing: 7) {
                    ForEach(allSpeciesChips, id: \.self) { sp in
                        let isSelected = selectedSpecies.contains(sp)
                        Button {
                            if isSelected {
                                selectedSpecies.remove(sp)
                            } else {
                                selectedSpecies.insert(sp)
                            }
                        } label: {
                            Text(sp)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(isSelected ? .white : AppTheme.primaryInk(for: scheme))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(isSelected ? AppTheme.primeGreenDeep : AppTheme.subtleBentoSurface(for: scheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    TextField("Thêm loài cá khác...", text: $customSpeciesInput)
                        .font(.system(size: 13))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(AppTheme.subtleBentoSurface(for: scheme)))

                    Button("Thêm") {
                        let cleaned = customSpeciesInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !cleaned.isEmpty {
                            selectedSpecies.insert(cleaned)
                            customSpeciesInput = ""
                        }
                    }
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(AppTheme.obsidian))
                    .buttonStyle(.plain)
                }
            }

            // Water clarity & Star Rating
            HStack {
                Text("Độ trong nước")
                    .font(.system(size: 13.5, weight: .medium))
                Spacer()
                Picker("Độ trong", selection: $waterClarity) {
                    ForEach(WaterClarity.allCases) { wc in
                        Text(wc.rawValue).tag(wc)
                    }
                }
                .pickerStyle(.menu)
            }

            HStack {
                Text("Đánh giá chuyến đi")
                    .font(.system(size: 13.5, weight: .medium))
                Spacer()
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { star in
                        Button {
                            rating = star
                        } label: {
                            Image(systemName: star <= rating ? "star.fill" : "star")
                                .font(.system(size: 18))
                                .foregroundStyle(star <= rating ? AppTheme.midAmber : AppTheme.secondaryInk(for: scheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            TextField("Mồi câu sử dụng (VD: Cơm trộn ruốc, tôm sống, mồi giả...)", text: $baitUsed)
                .font(.system(size: 14))
                .padding(11)
                .background(RoundedRectangle(cornerRadius: 14).fill(AppTheme.subtleBentoSurface(for: scheme)))

            VStack(alignment: .leading, spacing: 6) {
                Text("Mô tả chi tiết chuyến đi")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))

                TextEditor(text: $notes)
                    .font(.system(size: 14))
                    .frame(minHeight: 110)
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AppTheme.subtleBentoSurface(for: scheme))
                    )
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    private func sectionHeader(chrome: ChromeIcon, title: String) -> some View {
        HStack(spacing: 8) {
            ChromeIconView(icon: chrome, size: 22, motion: .sheen)
            Text(title)
                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
        }
    }

    private func handleCameraTap() {
        guard CameraPickerView.isCameraAvailable else {
            showCameraUnavailableAlert = true
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                await MainActor.run {
                    if granted {
                        showCamera = true
                    } else {
                        showCameraDeniedAlert = true
                    }
                }
            }
        case .denied, .restricted:
            showCameraDeniedAlert = true
        @unknown default:
            showCameraDeniedAlert = true
        }
    }

    private func syncMiniMapCamera() {
        withAnimation(.easeInOut(duration: 0.3)) {
            miniMapPosition = .region(
                MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                )
            )
        }
    }

    private func refreshPlannedWeather() {
        guard let loc = activeLocation else { return }
        Task {
            await weatherService.refreshIfNeeded(
                latitude: loc.latitude,
                longitude: loc.longitude,
                marineLatitude: loc.marineLatitude,
                marineLongitude: loc.marineLongitude,
                force: false
            )
        }
    }

    private func saveTrip() {
        let parsedWeight = Double(totalWeightText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let chosenLocation = activeLocation
        var linkedSpot = availableSpots.first { $0.id == selectedSpotID }
        let cleanedSpotName = spotName.trimmingCharacters(in: .whitespacesAndNewlines)

        // Optionally create a reusable permanent FishingSpot from the pinned GPS coordinates
        if linkedSpot == nil && saveAsNewSpot {
            let newSpot = FishingSpot(
                name: cleanedSpotName.isEmpty ? title : cleanedSpotName,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                terrain: newSpotTerrain,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                isFavorite: true,
                location: chosenLocation
            )
            modelContext.insert(newSpot)
            linkedSpot = newSpot
        }

        let lunarText = plannedLunarDate.shortSlashString
        let tideText = plannedTideCycle.rawValue
        let speciesArray = Array(selectedSpecies).sorted()

        let trip: FishingTrip
        if let existing = editingTrip {
            trip = existing
            trip.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            trip.startDate = startDate
            trip.endDate = endDate
            trip.locationName = chosenLocation?.name ?? trip.locationName
            trip.spotName = cleanedSpotName
            trip.latitude = coordinate.latitude
            trip.longitude = coordinate.longitude
            trip.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            trip.baitUsed = baitUsed.trimmingCharacters(in: .whitespacesAndNewlines)
            trip.species = speciesArray
            trip.catchCount = catchCount
            trip.totalWeightKg = parsedWeight
            trip.rating = rating
            trip.waterClarity = waterClarity
            trip.lunarDateSnapshot = lunarText
            trip.tideCategorySnapshot = tideText
            trip.location = chosenLocation
            trip.spot = linkedSpot
            trip.updatedAt = Date()

            for removed in removedExistingPhotos {
                PhotoStorageService.shared.deletePhotoFiles(
                    imageFileName: removed.imageFileName,
                    thumbnailFileName: removed.thumbnailFileName
                )
                syncService.recordDeletedPhoto(id: removed.id)
                trip.photos?.removeAll { $0.id == removed.id }
                modelContext.delete(removed)
            }
        } else {
            trip = FishingTrip(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                startDate: startDate,
                endDate: endDate,
                locationName: chosenLocation?.name ?? "Vũng Rô",
                spotName: cleanedSpotName,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                baitUsed: baitUsed.trimmingCharacters(in: .whitespacesAndNewlines),
                species: speciesArray,
                catchCount: catchCount,
                totalWeightKg: parsedWeight,
                rating: rating,
                waterClarity: waterClarity,
                lunarDateSnapshot: lunarText,
                tideCategorySnapshot: tideText,
                location: chosenLocation,
                spot: linkedSpot
            )
            modelContext.insert(trip)
        }

        // Persist newly captured / chosen catch photos locally AND in SwiftData external storage for sync
        for pending in pendingPhotos {
            if let saved = PhotoStorageService.shared.saveCatchImageWithData(pending.image) {
                let catchPhoto = CatchPhoto(
                    imageFileName: saved.imageFileName,
                    thumbnailFileName: saved.thumbnailFileName,
                    caption: pending.caption.trimmingCharacters(in: .whitespacesAndNewlines),
                    species: speciesArray.first ?? "",
                    weightKg: 0,
                    capturedAt: startDate,
                    imageData: saved.fullData,
                    thumbnailData: saved.thumbData,
                    trip: trip
                )
                modelContext.insert(catchPhoto)
                if trip.photos == nil {
                    trip.photos = [catchPhoto]
                } else {
                    trip.photos?.append(catchPhoto)
                }
            }
        }

        trip.updatedAt = Date()
        try? modelContext.save()
        syncService.notifyLocalDataChanged()
        dismiss()
    }
}
