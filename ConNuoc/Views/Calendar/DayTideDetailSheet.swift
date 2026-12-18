import SwiftUI

/// Rich Day Detail Sheet opened directly when tapping ANY date on the Monthly Calendar or Dashboard 7-day strip.
/// Features:
/// - Prev/Next day stepper right inside the header for effortless day-by-day browsing
/// - Full Solar + Vietnamese Lunar + Can Chi + Sunrise/Sunset + Moon Phase
/// - Interactive 24h Tide Spectrum Wave Chart with haptic scrubbing
/// - Live Open-Meteo Weather & Wave Forecast for that exact date
/// - Golden Fishing Windows + Local Bay Advice + Target Species
/// - Logged Fishing Trips on that day (tap to inspect) + Quick "Schedule / Log Trip" CTA
struct DayTideDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @Binding var activeDate: Date
    let location: FishingLocation?
    let trips: [FishingTrip]
    let weatherService: MarineWeatherService
    var onSelectTrip: (FishingTrip) -> Void
    var onCreateTrip: (Date) -> Void

    private let calendar = VietnameseLunarCalendar.vietnamCalendar

    private var weatherBundle: MarineWeatherBundle? {
        guard let loc = location else { return nil }
        return weatherService.cachedBundle(latitude: loc.latitude, longitude: loc.longitude)
    }

    private var forecast: DailyTideForecast {
        TideCalculator.forecast(
            for: activeDate,
            locationName: location?.name ?? "Vũng Rô",
            latitude: location?.latitude ?? 12.8685,
            longitude: location?.longitude ?? 109.4152,
            phaseOffsetMinutes: location?.tidePhaseOffsetMinutes ?? 0,
            amplitudeScale: location?.tideAmplitudeScale ?? 1.0,
            liveHourlyMSL: weatherBundle?.liveHourlySeaLevel(for: activeDate)
        )
    }

    private var dayWeather: DailyWeatherForecast? {
        weatherBundle?.forecast(for: activeDate)
    }

    private var tripsOnActiveDate: [FishingTrip] {
        let key = MarineWeatherBundle.dayKey(from: activeDate)
        return trips
            .filter { MarineWeatherBundle.dayKey(from: $0.startDate) == key }
            .sorted { $0.startDate < $1.startDate }
    }

    private var solarDateTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = calendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        return f.string(from: activeDate).capitalized
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = calendar.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    var body: some View {
        let f = forecast

        NavigationStack {
            ZStack {
                AmbientOceanBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Solar & Lunar Identity + Prev/Next Day Switcher
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .center, spacing: 10) {
                                Button { shiftDay(by: -1) } label: {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(solarDateTitle)
                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text("\(f.lunarDate.fullVietnameseString) • \(f.lunarDate.canChiDay)")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                }

                                Spacer(minLength: 4)

                                AnimatedMeteoconView(icon: f.lunarDate.meteoconMoon, size: 44, liveAnimated: true)

                                Button { shiftDay(by: 1) } label: {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                                }
                                .buttonStyle(.plain)
                            }
                            .sensoryFeedback(.selection, trigger: activeDate)

                            Divider().opacity(0.35)

                            HStack(spacing: 10) {
                                sunChip(meteocon: .sunrise, label: "Bình minh", value: timeString(f.sunrise))
                                sunChip(meteocon: .sunset, label: "Hoàng hôn", value: timeString(f.sunset))
                                sunChip(meteocon: f.lunarDate.meteoconMoon, label: "Sáng trăng", value: "\(Int(round(f.lunarDate.illuminationFraction * 100)))%")
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Interactive 24h Spectrum Tide Wave Chart
                        TideSpectrumWaveCard(
                            forecast: f,
                            title: "Biểu đồ Con Nước 24h • \(f.locationName)"
                        )

                        // Weather & Marine Forecast for this exact day
                        PlannedDayWeatherCard(
                            date: activeDate,
                            locationName: f.locationName,
                            dailyForecast: dayWeather,
                            isLoading: location.map { weatherService.isLoading(latitude: $0.latitude, longitude: $0.longitude) } ?? false,
                            isOffline: weatherService.isOfflineFallback,
                            onRefresh: {
                                guard let loc = location else { return }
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

                        // Logged Trips on This Day
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                ChromeIconView(icon: .fishingRod, size: 22, motion: .none)
                                Text("Chuyến đi câu trong ngày")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                Spacer()
                                Text("\(tripsOnActiveDate.count) chuyến")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                            }

                            if tripsOnActiveDate.isEmpty {
                                Text("Chưa có lịch trình câu cá nào cho ngày này. Nhấn nút bên dưới để tạo chuyến đi mới kèm tọa độ GPS và chụp ảnh thành quả.")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(AppTheme.subtleBentoSurface(for: scheme))
                                    )
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(tripsOnActiveDate) { trip in
                                        Button {
                                            dismiss()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                                onSelectTrip(trip)
                                            }
                                        } label: {
                                            TripEventRowCard(trip: trip)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Golden Fishing Windows
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                ChromeIconView(icon: .sparkles, size: 22, motion: .none)
                                Text("Khung giờ vàng thả câu")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }

                            ForEach(f.goldenWindows) { win in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(win.label)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        Text("Dòng chảy & ánh sáng kích thích cá ăn mạnh")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                    }
                                    Spacer()
                                    Text(win.rangeString)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(AppTheme.obsidian))
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(AppTheme.subtleBentoSurface(for: scheme))
                                )
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Local Guidance + Target Species
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                ChromeIconView(icon: .fish, size: 22, motion: .none)
                                Text("Kinh nghiệm câu tại \(f.locationName)")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }

                            Text(f.localAdvice)
                                .font(.system(size: 13.5))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)

                            if f.lunarDate.isTraditionalBadTideDay {
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(AppTheme.coralRed)
                                    Text("Lưu ý dân gian: Ngày con nước yếu/ròng trong tháng \(f.lunarDate.month) ÂL — nên ưu tiên câu bè và canh đúng giờ nước lên.")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(AppTheme.coralRed)
                                }
                                .padding(10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(AppTheme.coralRed.opacity(0.11))
                                )
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(f.recommendedSpecies, id: \.self) { sp in
                                        Text(sp)
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 6)
                                            .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Primary CTA
                        Button {
                            let targetDate = activeDate
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                onCreateTrip(targetDate)
                            }
                        } label: {
                            Label("Lên lịch đi câu ngày này", systemImage: "plus.circle.fill")
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(Capsule().fill(AppTheme.obsidian))
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                }
            }
            .navigationTitle("Chi tiết ngày câu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func shiftDay(by offset: Int) {
        if let next = calendar.date(byAdding: .day, value: offset, to: activeDate) {
            withAnimation(.snappy(duration: 0.22)) {
                activeDate = next
            }
        }
    }

    private func sunChip(meteocon: MeteoconIcon, label: String, value: String) -> some View {
        HStack(spacing: 6) {
            AnimatedMeteoconView(icon: meteocon, size: 26, liveAnimated: false)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.subtleBentoSurface(for: scheme))
        )
    }
}
