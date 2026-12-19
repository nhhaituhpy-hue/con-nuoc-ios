import SwiftUI
import SwiftData

/// Fishing History & Catch Photo Gallery screen allowing users to review all past trips,
/// filter by location (Vũng Rô, Đầm Môn, etc.) or tide cycle, and browse all captured catch photos.
struct TripHistoryView: View {
    @Environment(\.colorScheme) private var scheme

    let locations: [FishingLocation]
    let trips: [FishingTrip]
    let syncService: DeviceSyncService

    var onSelectTrip: (FishingTrip) -> Void
    var onCreateTrip: () -> Void
    var onOpenSyncSheet: () -> Void

    @State private var selectedSegment: HistorySegment = .trips
    @State private var selectedLocationFilter: String = "Tất cả"
    @State private var searchText: String = ""
    @State private var lightboxPhoto: CatchPhoto? = nil

    enum HistorySegment: String, CaseIterable, Identifiable {
        case trips = "Chuyến đi"
        case gallery = "Ảnh thành quả"
        var id: String { rawValue }
    }

    private var locationFilterOptions: [String] {
        var names = ["Tất cả"]
        for loc in locations where !names.contains(loc.name) {
            names.append(loc.name)
        }
        return names
    }

    private var filteredTrips: [FishingTrip] {
        trips
            .filter { trip in
                if selectedLocationFilter != "Tất cả" && trip.locationName != selectedLocationFilter {
                    return false
                }
                let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !q.isEmpty else { return true }
                return trip.title.lowercased().contains(q)
                    || trip.spotName.lowercased().contains(q)
                    || trip.notes.lowercased().contains(q)
                    || trip.speciesRaw.lowercased().contains(q)
                    || trip.locationName.lowercased().contains(q)
            }
            .sorted { $0.startDate > $1.startDate }
    }

    private var allFilteredPhotos: [CatchPhoto] {
        filteredTrips.flatMap { $0.sortedPhotos }
    }

    private var totalWeightKg: Double {
        filteredTrips.reduce(0) { $0 + $1.totalWeightKg }
    }

    private var totalFishCount: Int {
        filteredTrips.reduce(0) { $0 + $1.catchCount }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Lịch sử câu")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        Text("Theo dõi hành trình, điểm câu & bộ sưu tập cá")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    }
                    Spacer()

                    HStack(spacing: 8) {
                        Button(action: onOpenSyncSheet) {
                            let isConnected = syncService.isICloudSyncActive || !syncService.connectedPeerNames.isEmpty
                            let symbolName = syncService.isICloudSyncActive
                                ? "icloud.and.arrow.up.fill"
                                : (!syncService.connectedPeerNames.isEmpty ? "arrow.triangle.2.circlepath.circle.fill" : "arrow.triangle.2.circlepath")
                            ZStack(alignment: .topTrailing) {
                                Group {
                                    if #available(iOS 18.0, *) {
                                        Image(systemName: symbolName)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(isConnected ? AppTheme.primeGreenDeep : AppTheme.primaryInk(for: scheme))
                                            .symbolEffect(.rotate.byLayer, options: .repeat(.continuous), isActive: syncService.isSyncing)
                                    } else {
                                        Image(systemName: symbolName)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(isConnected ? AppTheme.primeGreenDeep : AppTheme.primaryInk(for: scheme))
                                            .symbolEffect(.pulse, isActive: syncService.isSyncing)
                                    }
                                }
                                .frame(width: 44, height: 44)
                                .scrollHeaderCircle()

                                if isConnected {
                                    Circle()
                                        .fill(AppTheme.primeGreenDeep)
                                        .frame(width: 9, height: 9)
                                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                                        .offset(x: -4, y: 4)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Đồng bộ iPhone và iPad")

                        Button(action: onCreateTrip) {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                .frame(width: 44, height: 44)
                                .scrollHeaderCircle()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 4)

                // Compact Summary Bento Strip
                HStack(spacing: 10) {
                    summaryStatTile(value: "\(filteredTrips.count)", label: "Chuyến đi", tint: AppTheme.oceanBlue)
                    summaryStatTile(value: String(format: "%.1f kg", totalWeightKg), label: "Tổng sản lượng", tint: AppTheme.primeGreenDeep)
                    summaryStatTile(value: "\(allFilteredPhotos.count)", label: "Ảnh lưu", tint: AppTheme.midAmber)
                }

                // Segmented Switcher (Trips vs Catch Gallery)
                HStack(spacing: 6) {
                    ForEach(HistorySegment.allCases) { seg in
                        let isActive = selectedSegment == seg
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedSegment = seg
                            }
                        } label: {
                            Text(seg.rawValue)
                                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(isActive ? .white : AppTheme.secondaryInk(for: scheme))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule().fill(isActive ? AppTheme.obsidian : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(5)
                .bentoGlassCard(cornerRadius: 999, elevated: false)

                // Search Bar + Location Filter Pills
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    TextField("Tìm theo địa điểm, loài cá, ghi chú...", text: $searchText)
                        .font(.system(size: 14))
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .bentoGlassCard(cornerRadius: 18, elevated: true)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(locationFilterOptions, id: \.self) { option in
                            let selected = selectedLocationFilter == option
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedLocationFilter = option
                                }
                            } label: {
                                Text(option)
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(selected ? .white : AppTheme.primaryInk(for: scheme))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule().fill(selected ? AppTheme.obsidian : AppTheme.cardSurface(for: scheme))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Content
                if selectedSegment == .trips {
                    tripsTimelineContent
                } else {
                    catchGalleryContent
                }
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.bottom, 110)
        }
        .fullScreenCover(item: $lightboxPhoto) { photo in
            CatchPhotoLightboxView(photo: photo)
        }
    }

    @ViewBuilder
    private var tripsTimelineContent: some View {
        if filteredTrips.isEmpty {
            emptyStateCard(
                icon: .history,
                title: "Chưa có lịch sử chuyến câu",
                subtitle: "Mỗi chuyến đi câu tại Vũng Rô, Đầm Môn kèm tọa độ GPS và hình ảnh sẽ được lưu vĩnh viễn tại đây."
            )
        } else {
            LazyVStack(spacing: 12) {
                ForEach(filteredTrips) { trip in
                    Button {
                        onSelectTrip(trip)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(formattedTripDate(trip.startDate))
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                Spacer()
                                if !trip.tideCategorySnapshot.isEmpty {
                                    Text("\(trip.lunarDateSnapshot) • \(trip.tideCategorySnapshot)")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AppTheme.primeGreenDeep)
                                }
                            }
                            .padding(.horizontal, 6)

                            TripEventRowCard(trip: trip)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var catchGalleryContent: some View {
        if allFilteredPhotos.isEmpty {
            emptyStateCard(
                icon: .images,
                title: "Chưa có ảnh thành quả nào",
                subtitle: "Chụp ảnh cá ngay trong lúc ghi chuyến đi để tạo bộ sưu tập thành quả của riêng bạn."
            )
        } else {
            let cols = [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ]
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(allFilteredPhotos) { photo in
                    Button {
                        lightboxPhoto = photo
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            if let img = PhotoStorageService.shared.loadThumbnail(for: photo) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 176)
                                    .frame(maxWidth: .infinity)
                                    .clipped()
                            } else {
                                Rectangle()
                                    .fill(AppTheme.subtleBentoSurface(for: scheme))
                                    .frame(height: 176)
                            }

                            LinearGradient(
                                colors: [.clear, Color.black.opacity(0.72)],
                                startPoint: .center,
                                endPoint: .bottom
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(photo.species.isEmpty ? (photo.trip?.locationName ?? "Thành quả") : photo.species)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)

                                HStack(spacing: 4) {
                                    Text(shortDate(photo.capturedAt))
                                    if photo.weightKg > 0 {
                                        Text("• \(String(format: "%.1fkg", photo.weightKg))")
                                    }
                                }
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.84))
                            }
                            .padding(10)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: Color.black.opacity(0.10), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func summaryStatTile(value: String, label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .bentoGlassCard(cornerRadius: 20, elevated: true)
    }

    private func emptyStateCard(icon: ChromeIcon, title: String, subtitle: String) -> some View {
        VStack(spacing: 12) {
            ChromeIconView(icon: icon, size: 48, motion: .float)
            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                .multilineTextAlignment(.center)
            Button(action: onCreateTrip) {
                Label("Ghi chuyến đi đầu tiên", systemImage: "plus.circle.fill")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(AppTheme.obsidian))
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    private func formattedTripDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        return f.string(from: date).capitalized
    }

    private func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "dd/MM/yy"
        return f.string(from: date)
    }
}
