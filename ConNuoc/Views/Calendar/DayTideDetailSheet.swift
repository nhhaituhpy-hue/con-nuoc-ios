import SwiftUI

/// Detailed Con Nước & Solunar Sheet opened from Calendar or Dashboard.
struct DayTideDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    let forecast: DailyTideForecast
    let weather: DailyWeatherForecast?
    var onCreateTrip: () -> Void

    private var solarDateTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        return f.string(from: forecast.date).capitalized
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientOceanBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Solar & Lunar Identity Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(solarDateTitle)
                                        .font(.system(size: 18, weight: .bold, design: .rounded))
                                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                    Text("\(forecast.lunarDate.fullVietnameseString) • Năm \(forecast.lunarDate.canChiYear)")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                }
                                Spacer()
                                AnimatedMeteoconView(icon: forecast.lunarDate.meteoconMoon, size: 48, liveAnimated: true)
                            }

                            Divider().opacity(0.4)

                            HStack(spacing: 10) {
                                sunChip(meteocon: .sunrise, label: "Bình minh", value: timeString(forecast.sunrise))
                                sunChip(meteocon: .sunset, label: "Hoàng hôn", value: timeString(forecast.sunset))
                                sunChip(meteocon: forecast.lunarDate.meteoconMoon, label: "Sáng trăng", value: "\(Int(round(forecast.lunarDate.illuminationFraction * 100)))%")
                            }
                        }
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Interactive 24h Spectrum Tide Wave Chart
                        TideSpectrumWaveCard(
                            forecast: forecast,
                            title: "Biểu đồ Con Nước 24h • \(forecast.locationName)"
                        )

                        // Golden Fishing Windows
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                ChromeIconView(icon: .sparkles, size: 22, motion: .float)
                                Text("Khung giờ vàng thả câu")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }

                            ForEach(forecast.goldenWindows) { win in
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

                        // Local Guidance + Target Species for Vũng Rô / Đầm Môn
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                ChromeIconView(icon: .fish, size: 22, motion: .wiggle)
                                Text("Kinh nghiệm câu tại \(forecast.locationName)")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }

                            Text(forecast.localAdvice)
                                .font(.system(size: 13.5))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)

                            if forecast.lunarDate.isTraditionalBadTideDay {
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(AppTheme.coralRed)
                                    Text("Lưu ý dân gian: Ngày con nước yếu/ròng trong tháng \(forecast.lunarDate.month) ÂL — nên ưu tiên câu bè và canh đúng giờ nước lên.")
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
                                    ForEach(forecast.recommendedSpecies, id: \.self) { sp in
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

                        // Weather Forecast if available for this day
                        if weather != nil {
                            PlannedDayWeatherCard(
                                date: forecast.date,
                                locationName: forecast.locationName,
                                dailyForecast: weather,
                                isLoading: false,
                                isOffline: false
                            )
                        }

                        // CTA to schedule trip on this date
                        Button(action: onCreateTrip) {
                            Label("Lên lịch đi câu ngày này", systemImage: "plus.circle.fill")
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(Capsule().fill(AppTheme.obsidian))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Chi tiết Con Nước")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .fontWeight(.semibold)
                }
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
