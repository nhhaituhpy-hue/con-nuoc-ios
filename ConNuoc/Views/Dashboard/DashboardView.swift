import SwiftUI
import SwiftData

/// Dribbble-inspired Fishing Analytics & Today's Conditions Dashboard:
/// Location Switcher (Vũng Rô / Đầm Môn) -> Hero Tide Spectrum Wave Card ->
/// 2x2 Bento KPI Grid -> 7-Day Weather & Con Nước Forecast Strip -> Recent Trips.
struct DashboardView: View {
    @Environment(\.colorScheme) private var scheme

    let locations: [FishingLocation]
    @Binding var selectedLocation: FishingLocation?
    let trips: [FishingTrip]
    let spots: [FishingSpot]
    let weatherService: MarineWeatherService
    let syncService: DeviceSyncService

    var onCreateTripForDate: (Date) -> Void
    var onSelectTrip: (FishingTrip) -> Void
    var onOpenAddLocation: () -> Void
    var onSwitchToHistory: () -> Void

    @State private var detailDate: Date = Date()
    @State private var showDetailSheet: Bool = false
    @State private var showInfoSheet: Bool = false

    private let calendar = VietnameseLunarCalendar.vietnamCalendar

    private var activeLocation: FishingLocation? {
        selectedLocation ?? locations.first
    }

    private var todayForecast: DailyTideForecast {
        let today = Date()
        return TideCalculator.forecast(
            for: today,
            locationName: activeLocation?.name ?? "Vũng Rô",
            latitude: activeLocation?.latitude ?? 12.8685,
            longitude: activeLocation?.longitude ?? 109.4152,
            phaseOffsetMinutes: activeLocation?.tidePhaseOffsetMinutes ?? 0,
            amplitudeScale: activeLocation?.tideAmplitudeScale ?? 1.0,
            liveHourlyMSL: weatherBundle?.liveHourlySeaLevel(for: today)
        )
    }

    private var weatherBundle: MarineWeatherBundle? {
        guard let loc = activeLocation else { return nil }
        return weatherService.cachedBundle(latitude: loc.latitude, longitude: loc.longitude)
    }

    private var upcoming7Days: [Date] {
        let start = calendar.startOfDay(for: Date())
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var thisMonthTrips: [FishingTrip] {
        trips.filter { calendar.isDate($0.startDate, equalTo: Date(), toGranularity: .month) }
    }

    private var totalWeightKg: Double {
        trips.reduce(0) { $0 + $1.totalWeightKg }
    }

    private var totalPhotoCount: Int {
        trips.reduce(0) { $0 + $1.photoList.count }
    }

    private var todayHeaderSubtitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = calendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        let solar = f.string(from: Date()).capitalized
        return "\(solar) • \(todayForecast.lunarDate.shortSlashString)"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Header (Clean 2-row Dribbble layout — zero pill wrapping on any iPhone width)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center) {
                        HStack(spacing: 8) {
                            ChromeIconView(icon: .fishingRod, size: 32, motion: .none)
                            Text("Fishing")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                .lineLimit(1)
                        }

                        Spacer()

                        HStack(spacing: 8) {
                            Button {
                                refreshWeather(force: true)
                            } label: {
                                let isRefreshing = activeLocation.map {
                                    weatherService.isLoading(latitude: $0.latitude, longitude: $0.longitude)
                                } ?? false
                                StatefulRefreshIcon(
                                    isLoading: isRefreshing,
                                    isOffline: weatherService.isOfflineFallback,
                                    size: 15
                                )
                                .frame(width: 38, height: 38)
                                .scrollHeaderCircle()
                            }
                            .buttonStyle(.plain)

                            Button {
                                showInfoSheet = true
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: "info.circle")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        .frame(width: 38, height: 38)
                                        .scrollHeaderCircle()

                                    if syncService.isICloudSyncActive || !syncService.connectedPeerNames.isEmpty {
                                        Circle()
                                            .fill(AppTheme.primeGreenDeep)
                                            .frame(width: 8, height: 8)
                                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.2))
                                            .offset(x: -3, y: 3)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Đồng bộ & Thông tin")
                        }
                    }

                    HStack(alignment: .center, spacing: 10) {
                        LocationPickerPill(
                            locations: locations,
                            selectedLocation: $selectedLocation,
                            onAddLocation: onOpenAddLocation
                        )

                        Spacer(minLength: 4)

                        Text(todayHeaderSubtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
                .padding(.top, 4)

                // Hero Spectrum Tide Wave Chart (Direct Dribbble "Performance Trends" visual adaptation)
                TideSpectrumWaveCard(
                    forecast: todayForecast,
                    title: "Xu hướng Con Nước • \(activeLocation?.name ?? "Vũng Rô")",
                    onDetailTap: {
                        detailDate = Date()
                        showDetailSheet = true
                    }
                )

                // Dribbble 2x2 Bento KPI Grid (Static 2x2 HStack rows — zero LazyVGrid scroll layout thrashing)
                let mainPeak = todayForecast.primaryHighTide
                let peakSummary = mainPeak.map { "Đỉnh \($0.timeString) • \(String(format: "%.1fm", $0.heightMeters))" }
                    ?? "\(todayForecast.currentFlowState.shortLabel) • \(String(format: "%.1fm", todayForecast.maxHeightMeters))"
                let golden = todayForecast.primaryGoldenWindow

                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        BentoMetricCard(
                            title: "Con nước ÂL",
                            value: todayForecast.cycleCategory.shortBadge,
                            badgeText: "M\(todayForecast.lunarDate.day)",
                            badgeColor: AppTheme.dotColor(for: todayForecast.cycleCategory),
                            badgeDarkText: todayForecast.cycleCategory == .springStrong,
                            subtitle: peakSummary,
                            progress: Double(todayForecast.fishingScore) / 100.0,
                            iconKind: .meteocon(todayForecast.lunarDate.meteoconMoon, live: true),
                            symbolTint: AppTheme.color(for: todayForecast.cycleCategory)
                        )
                        .frame(maxWidth: .infinity)

                        weatherBentoCard
                            .frame(maxWidth: .infinity)
                    }

                    HStack(spacing: 12) {
                        BentoMetricCard(
                            title: "Giờ vàng câu",
                            value: golden.map { shortStart($0.start) } ?? "05:30",
                            badgeText: golden?.label == "Đón nước lên" ? "Lên" : "Sáng",
                            badgeColor: AppTheme.primeGreen,
                            badgeDarkText: true,
                            subtitle: golden?.rangeString ?? "Bình minh",
                            progress: Double(golden?.score ?? 82) / 100.0,
                            iconKind: .chrome(.sparkles, .none),
                            symbolTint: AppTheme.midAmber
                        )
                        .frame(maxWidth: .infinity)

                        BentoMetricCard(
                            title: "Thành quả",
                            value: totalWeightKg > 0 ? String(format: "%.1fkg", totalWeightKg) : "\(trips.count)",
                            badgeText: "\(totalPhotoCount) ảnh",
                            badgeColor: AppTheme.oceanBlue,
                            badgeDarkText: false,
                            subtitle: "\(thisMonthTrips.count) chuyến tháng này • \(spots.count) điểm",
                            progress: min(1.0, max(0.15, Double(max(trips.count, 1)) / 10.0)),
                            iconKind: .chrome(.fish, .none),
                            symbolTint: AppTheme.seaTeal
                        )
                        .frame(maxWidth: .infinity)
                    }
                }

                // 7-Day Fishing Forecast Strip (Weather + Wave + Lunar Con Nước)
                upcomingSevenDaySection

                // Local Bay Advice Card for Vũng Rô / Đầm Môn
                localGuidanceCard

                // Recent or Upcoming Fishing Trips
                recentTripsSection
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
        .sheet(isPresented: $showDetailSheet) {
            DayTideDetailSheet(
                activeDate: $detailDate,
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
        .sheet(isPresented: $showInfoSheet) {
            AppInfoSheet(weatherService: weatherService, syncService: syncService)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(32)
        }
    }

    private var weatherBentoCard: some View {
        if let curr = weatherBundle?.current {
            let waveText = curr.waveHeightMeters.map { String(format: "Sóng %.1fm", $0) } ?? "Vịnh kín gió"
            return BentoMetricCard(
                title: "Thời tiết biển",
                value: "\(Int(round(curr.temperatureC)))°C",
                badgeText: curr.safety.badgeText,
                badgeColor: AppTheme.color(for: curr.safety),
                badgeDarkText: curr.safety == .ideal,
                subtitle: "Gió \(curr.windCompass) \(Int(round(curr.windSpeedKmh)))km/h • \(waveText)",
                progress: curr.safety.scoreMultiplier,
                iconKind: .meteocon(curr.weatherInfo.meteocon, live: true),
                symbolTint: AppTheme.oceanBlue
            )
        } else {
            return BentoMetricCard(
                title: "Thời tiết biển",
                value: "—",
                badgeText: weatherService.isOfflineFallback ? "Offline" : "Đang tải",
                badgeColor: AppTheme.midAmber,
                badgeDarkText: true,
                subtitle: "Open-Meteo Marine",
                progress: 0.5,
                iconKind: .meteocon(.partlyCloudyDay, live: true),
                symbolTint: AppTheme.oceanBlue
            )
        }
    }

    private var upcomingSevenDaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dự báo 7 ngày đi câu")
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    Text("Kết hợp Thời tiết Open-Meteo • Sóng biển • Con nước Âm lịch")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }
                Spacer()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(upcoming7Days, id: \.self) { dayDate in
                        let lunar = VietnameseLunarCalendar.lunarDate(from: dayDate)
                        let cycle = TideCalculator.cycleCategory(for: lunar.day)
                        let dayWeather = weatherBundle?.forecast(for: dayDate)
                        let isToday = calendar.isDateInToday(dayDate)

                        Button {
                            detailDate = dayDate
                            showDetailSheet = true
                        } label: {
                            VStack(spacing: 7) {
                                Text(isToday ? "Hôm nay" : shortWeekday(dayDate))
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(isToday ? .white : AppTheme.primaryInk(for: scheme))

                                Text("\(calendar.component(.day, from: dayDate))/\(calendar.component(.month, from: dayDate))")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(isToday ? Color.white.opacity(0.85) : AppTheme.secondaryInk(for: scheme))

                                Text("\(lunar.day)/\(lunar.month) ÂL")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundStyle(isToday ? AppTheme.primeGreen : AppTheme.color(for: cycle))

                                AnimatedMeteoconView(
                                    icon: dayWeather?.weatherInfo.meteocon ?? .partlyCloudyDay,
                                    size: 32,
                                    liveAnimated: false
                                )

                                if let dw = dayWeather {
                                    Text("\(Int(round(dw.tempMaxC)))°/\(Int(round(dw.tempMinC)))°")
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(isToday ? .white : AppTheme.primaryInk(for: scheme))

                                    HStack(spacing: 3) {
                                        Image(systemName: "drop.fill")
                                            .font(.system(size: 8))
                                        Text("\(dw.precipitationProbabilityMax)%")
                                            .font(.system(size: 10, weight: .medium))
                                    }
                                    .foregroundStyle(isToday ? Color.white.opacity(0.82) : AppTheme.oceanBlue)

                                    if let wave = dw.waveHeightMaxMeters {
                                        Text(String(format: "Sóng %.1fm", wave))
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundStyle(isToday ? Color.white.opacity(0.75) : AppTheme.secondaryInk(for: scheme))
                                    }
                                } else {
                                    Text(cycle.shortBadge)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(isToday ? .white : AppTheme.primaryInk(for: scheme))
                                }

                                Circle()
                                    .fill(AppTheme.dotColor(for: cycle))
                                    .frame(width: 7, height: 7)
                            }
                            .frame(width: 82)
                            .padding(.vertical, 12)
                            .background {
                                if isToday {
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .fill(AppTheme.obsidian)
                                }
                            }
                            .modifier(ConditionalBentoCard(apply: !isToday))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var localGuidanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ChromeIconView(icon: .waves, size: 22, motion: .float)
                Text("Gợi ý câu hôm nay • \(activeLocation?.name ?? "Vũng Rô")")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                Spacer()
            }

            Text(todayForecast.localAdvice)
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(todayForecast.recommendedSpecies, id: \.self) { fish in
                        HStack(spacing: 5) {
                            ChromeIconView(icon: .fish, size: 15, motion: .none)
                            Text(fish)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                    }
                }
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 24, elevated: true)
    }

    private var recentTripsSection: some View {
        let sorted = trips.sorted { $0.startDate > $1.startDate }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Chuyến đi gần đây")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                Spacer()
                if !sorted.isEmpty {
                    Button("Xem tất cả") {
                        onSwitchToHistory()
                    }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.oceanBlue)
                }
            }

            if sorted.isEmpty {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.oceanBlue.opacity(0.14))
                            .frame(width: 48, height: 48)
                        ChromeIconView(icon: .cameraPlus, size: 26, motion: .float)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Bắt đầu nhật ký câu cá")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        Text("Ghi giờ đi – về, ghim tọa độ Vũng Rô / Đầm Môn và chụp ảnh cá ngay trên app.")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    }

                    Spacer()

                    Button {
                        onCreateTripForDate(Date())
                    } label: {
                        Text("Ghi ngay")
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
            } else {
                VStack(spacing: 10) {
                    ForEach(sorted.prefix(3)) { trip in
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

    private func refreshWeather(force: Bool) {
        guard let loc = activeLocation else { return }
        Task {
            await weatherService.refreshIfNeeded(
                latitude: loc.latitude,
                longitude: loc.longitude,
                marineLatitude: loc.marineLatitude,
                marineLongitude: loc.marineLongitude,
                force: force
            )
        }
    }

    private func shortStart(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = calendar.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func shortWeekday(_ date: Date) -> String {
        let wd = calendar.component(.weekday, from: date)
        switch wd {
        case 1: return "CN"
        case 2: return "Th 2"
        case 3: return "Th 3"
        case 4: return "Th 4"
        case 5: return "Th 5"
        case 6: return "Th 6"
        default: return "Th 7"
        }
    }
}

private struct ConditionalBentoCard: ViewModifier {
    let apply: Bool
    func body(content: Content) -> some View {
        if apply {
            content.bentoGlassCard(cornerRadius: 22, elevated: true)
        } else {
            content
        }
    }
}
