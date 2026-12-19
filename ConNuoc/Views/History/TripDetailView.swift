import SwiftUI
import MapKit
import SwiftData

/// Full detail view for a recorded fishing trip: catch photo gallery, interactive GPS mini-map,
/// solar/lunar/tide context, detailed notes, save-as-spot shortcut, edit & delete.
struct TripDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.modelContext) private var modelContext

    let trip: FishingTrip
    let locations: [FishingLocation]
    let weatherService: MarineWeatherService
    let locationManager: LocationManager
    let syncService: DeviceSyncService

    @State private var showEditSheet: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var selectedLightboxPhoto: CatchPhoto? = nil
    @State private var savedSpotBanner: Bool = false

    private var dateTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        return f.string(from: trip.startDate).capitalized
    }

    private var lunarSnapshot: String {
        if !trip.lunarDateSnapshot.isEmpty { return trip.lunarDateSnapshot }
        return VietnameseLunarCalendar.lunarDate(from: trip.startDate).fullVietnameseString
    }

    private var tideSnapshot: String {
        if !trip.tideCategorySnapshot.isEmpty { return trip.tideCategorySnapshot }
        let lunar = VietnameseLunarCalendar.lunarDate(from: trip.startDate)
        return TideCalculator.cycleCategory(for: lunar.day).rawValue
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientOceanBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Catch Photo Showcase Carousel
                        if !trip.sortedPhotos.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(trip.sortedPhotos) { photo in
                                        Button {
                                            selectedLightboxPhoto = photo
                                        } label: {
                                            ZStack(alignment: .bottomLeading) {
                                                if let img = PhotoStorageService.shared.loadFullImage(for: photo)
                                                    ?? PhotoStorageService.shared.loadThumbnail(for: photo) {
                                                    Image(uiImage: img)
                                                        .resizable()
                                                        .scaledToFill()
                                                        .frame(width: 260, height: 220)
                                                        .clipped()
                                                }
                                                if !photo.caption.isEmpty || !photo.species.isEmpty {
                                                    LinearGradient(colors: [.clear, .black.opacity(0.68)], startPoint: .center, endPoint: .bottom)
                                                    VStack(alignment: .leading, spacing: 2) {
                                                        if !photo.species.isEmpty {
                                                            Text(photo.species)
                                                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                                                .foregroundStyle(.white)
                                                        }
                                                        if !photo.caption.isEmpty {
                                                            Text(photo.caption)
                                                                .font(.system(size: 11.5))
                                                                .foregroundStyle(Color.white.opacity(0.86))
                                                        }
                                                    }
                                                    .padding(12)
                                                }
                                            }
                                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                            .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // Header Summary Card
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(trip.title)
                                        .font(.system(size: 22, weight: .bold, design: .rounded))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    Text("\(dateTitle) • \(lunarSnapshot)")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                }
                                Spacer()
                                Text(trip.timeRangeText)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(AppTheme.obsidian))
                            }

                            HStack(spacing: 8) {
                                infoPill(chrome: .waves, text: tideSnapshot)
                                infoPill(chrome: .clock, text: trip.durationText)
                                infoPill(chrome: .droplets, text: trip.waterClarity.rawValue)
                            }

                            // Catch Metrics Row
                            HStack(spacing: 10) {
                                metricBox(title: "Số lượng", value: "\(trip.catchCount) con")
                                metricBox(title: "Trọng lượng", value: String(format: "%.1f kg", trip.totalWeightKg))
                                metricBox(title: "Đánh giá", value: String(repeating: "★", count: max(1, min(5, trip.rating))))
                            }

                            if !trip.species.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        ForEach(trip.species, id: \.self) { sp in
                                            Text(sp)
                                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                                        }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 26, elevated: true)

                        // Exact Pinned GPS Coordinate Map Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(trip.spotName.isEmpty ? trip.locationName : "\(trip.locationName) – \(trip.spotName)")
                                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    Text(trip.formattedCoordinates)
                                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                }
                                Spacer()
                                Button {
                                    openInMaps()
                                } label: {
                                    Label("Dẫn đường", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(AppTheme.oceanBlue))
                                }
                                .buttonStyle(.plain)
                            }

                            Map(initialPosition: .region(
                                MKCoordinateRegion(
                                    center: trip.coordinate,
                                    span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                                )
                            )) {
                                Marker(trip.spotName.isEmpty ? trip.title : trip.spotName, coordinate: trip.coordinate)
                                    .tint(AppTheme.primeGreenDeep)
                            }
                            .mapStyle(.hybrid)
                            .frame(height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                            if trip.spot == nil {
                                Button {
                                    saveCoordinateAsPermanentSpot()
                                } label: {
                                    Label(
                                        savedSpotBanner ? "Đã lưu vào danh sách Điểm câu!" : "Lưu tọa độ này vào Điểm câu yêu thích",
                                        systemImage: savedSpotBanner ? "checkmark.circle.fill" : "mappin.and.ellipse"
                                    )
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(savedSpotBanner ? AppTheme.primeGreenDeep : AppTheme.primaryInk(for: scheme))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                                }
                                .buttonStyle(.plain)
                                .disabled(savedSpotBanner)
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 26, elevated: true)

                        // Detailed Notes & Bait Card
                        if !trip.notes.isEmpty || !trip.baitUsed.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Ghi chú & Mồi câu")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))

                                if !trip.baitUsed.isEmpty {
                                    HStack(spacing: 8) {
                                        ChromeIconView(icon: .flame, size: 20, motion: .pulse)
                                        Text("Mồi sử dụng: \(trip.baitUsed)")
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    }
                                }

                                if !trip.notes.isEmpty {
                                    Text(trip.notes)
                                        .font(.system(size: 14))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.9))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .bentoGlassCard(cornerRadius: 24, elevated: true)
                        }

                        // Delete Button
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Xóa chuyến đi câu này", systemImage: "trash")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(AppTheme.coralRed)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(
                                    Capsule().fill(AppTheme.coralRed.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                }
            }
            .navigationTitle("Chi tiết chuyến câu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sửa") { showEditSheet = true }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showEditSheet) {
                TripEditorView(
                    locations: locations,
                    weatherService: weatherService,
                    locationManager: locationManager,
                    syncService: syncService,
                    editingTrip: trip
                )
            }
            .fullScreenCover(item: $selectedLightboxPhoto) { photo in
                CatchPhotoLightboxView(photo: photo)
            }
            .alert("Xóa chuyến đi câu?", isPresented: $showDeleteConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa", role: .destructive) {
                    deleteTrip()
                }
            } message: {
                Text("Toàn bộ ghi chú và hình ảnh thành quả của chuyến đi này sẽ bị xóa khỏi thiết bị.")
            }
        }
    }

    private func infoPill(chrome: ChromeIcon, text: String) -> some View {
        HStack(spacing: 5) {
            ChromeIconView(icon: chrome, size: 15, motion: .none)
            Text(text)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
    }

    private func metricBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
            Text(value)
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.subtleBentoSurface(for: scheme))
        )
    }

    private func openInMaps() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: trip.coordinate))
        item.name = trip.spotName.isEmpty ? trip.title : trip.spotName
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }

    private func saveCoordinateAsPermanentSpot() {
        let spot = FishingSpot(
            name: trip.spotName.isEmpty ? trip.title : trip.spotName,
            latitude: trip.latitude,
            longitude: trip.longitude,
            terrain: .fishCage,
            notes: trip.notes,
            isFavorite: true,
            location: trip.location
        )
        modelContext.insert(spot)
        trip.spot = spot
        trip.updatedAt = Date()
        try? modelContext.save()
        syncService.notifyLocalDataChanged()
        withAnimation { savedSpotBanner = true }
    }

    private func deleteTrip() {
        let deletedTripID = trip.id
        let deletedPhotoIDs = trip.photoList.map(\.id)
        for photo in trip.photoList {
            PhotoStorageService.shared.deletePhotoFiles(
                imageFileName: photo.imageFileName,
                thumbnailFileName: photo.thumbnailFileName
            )
        }
        modelContext.delete(trip)
        try? modelContext.save()
        syncService.recordDeletedTrip(id: deletedTripID, photoIDs: deletedPhotoIDs)
        dismiss()
    }
}

/// Full-screen pinch-to-zoom viewer for saved catch photos.
struct CatchPhotoLightboxView: View {
    @Environment(\.dismiss) private var dismiss
    let photo: CatchPhoto

    @State private var scale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let img = PhotoStorageService.shared.loadFullImage(for: photo)
                ?? PhotoStorageService.shared.loadThumbnail(for: photo) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = max(1.0, min(4.0, value.magnification))
                            }
                            .onEnded { _ in
                                withAnimation(.spring()) { scale = max(1.0, min(3.0, scale)) }
                            }
                    )
            }

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Color.white.opacity(0.18)))
                    }
                }
                .padding()

                Spacer()

                VStack(alignment: .leading, spacing: 4) {
                    if !photo.species.isEmpty || photo.weightKg > 0 {
                        Text([photo.species, photo.weightKg > 0 ? String(format: "%.1f kg", photo.weightKg) : ""].filter { !$0.isEmpty }.joined(separator: " • "))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    if !photo.caption.isEmpty {
                        Text(photo.caption)
                            .font(.system(size: 13.5))
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                    if let trip = photo.trip {
                        Text("\(trip.locationName) • \(trip.formattedCoordinates)")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.68))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(
                    LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                )
            }
        }
    }
}
