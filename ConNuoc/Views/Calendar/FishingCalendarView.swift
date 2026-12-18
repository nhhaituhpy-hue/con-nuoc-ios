import SwiftUI
import SwiftData

/// Main Calendar Screen faithfully adapting the Dribbble iPhone screen:
/// Header ("Lịch câu" + Search & Add Liquid Glass buttons) -> Location switcher ->
/// Solar/Lunar/Con Nước Month Card -> Selected Day Tide & Weather Forecast -> Trip Event Feed.
struct FishingCalendarView: View {
    @Environment(\.colorScheme) private var scheme

    let locations: [FishingLocation]
    @Binding var selectedLocation: FishingLocation?
    let trips: [FishingTrip]
    let weatherService: MarineWeatherService

    var onCreateTripForDate: (Date) -> Void
    var onSelectTrip: (FishingTrip) -> Void
    var onOpenAddLocation: () -> Void

    @State private var displayedMonth: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var showSearchBar: Bool = false
    @State private var searchText: String = ""
    @State private var showTideDetailSheet: Bool = false

    private let calendar = VietnameseLunarCalendar.vietnamCalendar

    private var activeLocation: FishingLocation? {
        selectedLocation ?? locations.first
    }

    private var selectedTideForecast: DailyTideForecast {
        TideCalculator.forecast(
            for: selectedDate,
            locationName: activeLocation?.name ?? "Vũng Rô",
            latitude: activeLocation?.latitude ?? 12.8685,
            longitude: activeLocation?.longitude ?? 109.4152,
            phaseOffsetMinutes: activeLocation?.tidePhaseOffsetMinutes ?? 0,
            amplitudeScale: activeLocation?.tideAmplitudeScale ?? 1.0
        )
    }

    private var selectedWeatherBundle: MarineWeatherBundle? {
        guard let loc = activeLocation else { return nil }
        return weatherService.cachedBundle(latitude: loc.latitude, longitude: loc.longitude)
    }

    private var selectedDayWeather: DailyWeatherForecast? {
        selectedWeatherBundle?.forecast(for: selectedDate)
    }

    private var filteredTripsForDay: [FishingTrip] {
        let key = MarineWeatherBundle.dayKey(from: selectedDate)
        let sameDay = trips.filter { MarineWeatherBundle.dayKey(from: $0.startDate) == key }
            .sorted { $0.startDate < $1.startDate }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return sameDay }
        return trips.filter { trip in
            trip.title.lowercased().contains(query)
                || trip.locationName.lowercased().contains(query)
                || trip.spotName.lowercased().contains(query)
                || trip.notes.lowercased().contains(query)
                || trip.speciesRaw.lowercased().contains(query)
        }.sorted { $0.startDate > $1.startDate }
    }

    private var selectedSectionTitle: String {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Kết quả tìm kiếm"
        }
        if calendar.isDateInToday(selectedDate) {
            return "Hôm nay"
        }
        if calendar.isDateInTomorrow(selectedDate) {
            return "Ngày mai"
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = calendar.timeZone
        f.dateFormat = "EEE, dd/MM"
        return f.string(from: selectedDate).capitalized
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Dribbble Top Header: Large "Lịch câu" + Circular Glass Search & Add buttons
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Lịch câu")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))

                        LocationPickerPill(
                            locations: locations,
                            selectedLocation: $selectedLocation,
                            onAddLocation: onOpenAddLocation
                        )
                    }

                    Spacer()

                    LiquidGlassGroup(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showSearchBar.toggle()
                                    if !showSearchBar { searchText = "" }
                                }
                            } label: {
                                Group {
                                    if showSearchBar {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    } else {
                                        ChromeIconView(icon: .search, size: 20, motion: .none)
                                    }
                                }
                                .frame(width: 44, height: 44)
                                .liquidGlassCircle(interactive: true)
                            }
                            .buttonStyle(.plain)

                            Button {
                                onCreateTripForDate(selectedDate)
                            } label: {
                                ChromeIconView(icon: .calendarPlus, size: 21, motion: .sheen)
                                    .frame(width: 44, height: 44)
                                    .liquidGlassCircle(interactive: true)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 4)

                if showSearchBar {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        TextField("Tìm chuyến câu, điểm câu, loài cá...", text: $searchText)
                            .font(.system(size: 14))
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .bentoGlassCard(cornerRadius: 18, elevated: true)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                // Solar + Lunar + Con Nước Monthly Grid Card (Tap ANY day to open full Day Detail Sheet)
                CalendarMonthGrid(
                    displayedMonth: $displayedMonth,
                    selectedDate: $selectedDate,
                    trips: trips,
                    onTapDate: { tapped in
                        selectedDate = tapped
                        showTideDetailSheet = true
                    }
                )

                // Selected Day Con Nước Summary Strip (Tap for full 24h Spectrum & Solunar Sheet)
                Button {
                    showTideDetailSheet = true
                } label: {
                    selectedDayTideBanner
                }
                .buttonStyle(.plain)

                // Planned Fishing Day Weather Forecast (Open-Meteo Free & Accurate up to 16 days)
                PlannedDayWeatherCard(
                    date: selectedDate,
                    locationName: activeLocation?.name ?? "Vũng Rô",
                    dailyForecast: selectedDayWeather,
                    isLoading: activeLocation.map { weatherService.isLoading(latitude: $0.latitude, longitude: $0.longitude) } ?? false,
                    isOffline: weatherService.isOfflineFallback,
                    onRefresh: {
                        guard let loc = activeLocation else { return }
                        Task {
                            await weatherService.refreshIfNeeded(
                                latitude: loc.latitude,
                                longitude: loc.longitude,
                                marineLatitude: loc.marineLatitude,
                                marineLongitude: loc.marineLongitude,
                                force: true
                            )
                        }
                    }
                )

                // Dribbble "Today" Trip Feed Section
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(selectedSectionTitle)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))

                        Spacer()

                        Text("\(filteredTripsForDay.count) chuyến câu")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    }

                    if filteredTripsForDay.isEmpty {
                        emptyDayCard
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filteredTripsForDay) { trip in
                                Button {
                                    onSelectTrip(trip)
                                } label: {
                                    TripEventRowCard(trip: trip)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.bottom, 110)
        }
        .refreshable {
            guard let loc = activeLocation else { return }
            await weatherService.refreshIfNeeded(
                latitude: loc.latitude,
                longitude: loc.longitude,
                marineLatitude: loc.marineLatitude,
                marineLongitude: loc.marineLongitude,
                force: true
            )
        }
        .sheet(isPresented: $showTideDetailSheet) {
            DayTideDetailSheet(
                activeDate: $selectedDate,
                location: activeLocation,
                trips: trips,
                weatherService: weatherService,
                onSelectTrip: onSelectTrip,
                onCreateTrip: { date in
                    onCreateTripForDate(date)
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(32)
        }
    }

    private var selectedDayTideBanner: some View {
        let f = selectedTideForecast
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                // Live SMIL-Animated Meteocon Moon Phase Badge
                ZStack {
                    Circle()
                        .fill(AppTheme.color(for: f.cycleCategory).opacity(0.15))
                        .frame(width: 50, height: 50)
                    AnimatedMeteoconView(icon: f.lunarDate.meteoconMoon, size: 46, liveAnimated: true)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(f.lunarDate.fullVietnameseString)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))

                        Text(f.cycleCategory.shortBadge)
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(f.cycleCategory == .springStrong ? AppTheme.obsidian : .white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(AppTheme.dotColor(for: f.cycleCategory)))
                    }

                    Text("\(f.lunarDate.moonPhaseName) • Năm \(f.lunarDate.canChiYear) • Ngày \(f.lunarDate.canChiDay)")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(f.fishingScore)%")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.spectrumColor(for: Double(f.fishingScore) / 100.0))
                    Text("Xem biểu đồ")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.oceanBlue)
                }
            }

            // Quick Peaks + Golden Window Strip (Meteocons Tide + Chrome Sparkles)
            HStack(spacing: 8) {
                if let high = f.nextHighTide {
                    compactChip(meteocon: .tideHigh, chrome: nil, title: "Lớn \(high.timeString)", sub: String(format: "%.1fm", high.heightMeters))
                }
                if let low = f.nextLowTide {
                    compactChip(meteocon: .tideLow, chrome: nil, title: "Ròng \(low.timeString)", sub: String(format: "%.1fm", low.heightMeters))
                }
                if let golden = f.primaryGoldenWindow {
                    compactChip(meteocon: nil, chrome: .sparkles, title: "Giờ vàng", sub: golden.rangeString)
                }
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 24, elevated: true)
    }

    private func compactChip(meteocon: MeteoconIcon?, chrome: ChromeIcon?, title: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if let mc = meteocon {
                    AnimatedMeteoconView(icon: mc, size: 18, liveAnimated: false)
                } else if let ch = chrome {
                    ChromeIconView(icon: ch, size: 15, motion: .none)
                }
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)
            }
            Text(sub)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.subtleBentoSurface(for: scheme))
        )
    }

    private var emptyDayCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.primeGreen.opacity(0.15))
                    .frame(width: 48, height: 48)
                ChromeIconView(icon: .calendarPlus, size: 26, motion: .float)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Chưa có chuyến đi câu nào")
                    .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                Text("Tạo lịch trình để ghi giờ đi – về, tọa độ GPS và lưu ảnh thành quả.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
            }

            Spacer()

            Button {
                onCreateTripForDate(selectedDate)
            } label: {
                Text("Tạo lịch")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(AppTheme.obsidian))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .bentoGlassCard(cornerRadius: 22, elevated: true)
    }
}
