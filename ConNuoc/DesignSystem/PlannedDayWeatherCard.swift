import SwiftUI

/// Reusable planned-fishing-day Weather & Marine Forecast card backed by Open-Meteo (free, accurate, offline-cached).
/// Displays daily weather summary, rain probability, wind speed/direction, wave height, safety assessment,
/// and an interactive hourly forecast strip for the chosen fishing date.
struct PlannedDayWeatherCard: View {
    @Environment(\.colorScheme) private var scheme

    let date: Date
    let locationName: String
    let dailyForecast: DailyWeatherForecast?
    let isLoading: Bool
    let isOffline: Bool
    var highlightWindow: (startHour: Int, endHour: Int)? = nil
    var onRefresh: (() -> Void)? = nil

    private var daySubtitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "EEEE, dd/MM/yyyy"
        return f.string(from: date).capitalized
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "cloud.sun.rain.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.oceanBlue)
                        Text("Dự báo thời tiết ngày câu")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    }
                    Text("\(locationName) • \(daySubtitle)")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }

                Spacer()

                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                } else if let onRefresh {
                    Button(action: onRefresh) {
                        Image(systemName: isOffline ? "wifi.slash" : "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(isOffline ? AppTheme.midAmber : AppTheme.secondaryInk(for: scheme))
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                    }
                    .buttonStyle(.plain)
                }
            }

            if let day = dailyForecast {
                // Main Summary Banner
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: day.weatherInfo.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 36))
                        .frame(width: 48, height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(AppTheme.oceanBlue.opacity(0.11))
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("\(Int(round(day.tempMinC)))° – \(Int(round(day.tempMaxC)))°C")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))

                            Text(day.safety.badgeText)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(day.safety == .ideal ? AppTheme.obsidian : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(AppTheme.color(for: day.safety)))
                        }

                        Text("\(day.weatherInfo.title) • \(day.safety.rawValue)")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    }

                    Spacer(minLength: 0)
                }

                // 4 Weather Metrics Pills
                HStack(spacing: 8) {
                    miniStat(
                        icon: "wind",
                        label: "Gió \(day.windCompass)",
                        value: "\(Int(round(day.windSpeedMaxKmh))) km/h",
                        tint: AppTheme.oceanBlue
                    )
                    miniStat(
                        icon: "cloud.rain.fill",
                        label: "Mưa",
                        value: "\(day.precipitationProbabilityMax)%",
                        tint: day.precipitationProbabilityMax >= 60 ? AppTheme.coralRed : AppTheme.seaTeal
                    )
                    miniStat(
                        icon: "water.waves",
                        label: "Sóng biển",
                        value: day.waveHeightMaxMeters.map { String(format: "%.1fm", $0) } ?? "—",
                        tint: (day.waveHeightMaxMeters ?? 0) >= 1.2 ? AppTheme.coralRed : AppTheme.primeGreenDeep
                    )
                }

                // Fishing Safety Advice
                Text(day.summaryAdvice)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.color(for: day.safety).opacity(0.10))
                    )

                // Hourly Timeline for the Planned Fishing Day
                if !day.hourlyPoints.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Theo khung giờ trong ngày")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(day.hourlyPoints.filter { $0.hour % 2 == 0 }) { pt in
                                    let isInTripWindow: Bool = {
                                        guard let win = highlightWindow else { return false }
                                        return pt.hour >= win.startHour && pt.hour <= win.endHour
                                    }()

                                    VStack(spacing: 5) {
                                        Text(String(format: "%02dh", pt.hour))
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(isInTripWindow ? .white : AppTheme.secondaryInk(for: scheme))

                                        Image(systemName: pt.weatherInfo.symbolName)
                                            .symbolRenderingMode(.multicolor)
                                            .font(.system(size: 16))

                                        Text("\(Int(round(pt.temperatureC)))°")
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundStyle(isInTripWindow ? .white : AppTheme.primaryInk(for: scheme))

                                        HStack(spacing: 2) {
                                            Image(systemName: "drop.fill")
                                                .font(.system(size: 8))
                                            Text("\(pt.precipitationProbability)%")
                                                .font(.system(size: 9.5, weight: .medium))
                                        }
                                        .foregroundStyle(isInTripWindow ? Color.white.opacity(0.85) : AppTheme.oceanBlue)

                                        Text("\(Int(round(pt.windSpeedKmh)))km")
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundStyle(isInTripWindow ? Color.white.opacity(0.75) : AppTheme.secondaryInk(for: scheme))
                                    }
                                    .frame(width: 56)
                                    .padding(.vertical, 9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(isInTripWindow ? AppTheme.obsidian : AppTheme.subtleBentoSurface(for: scheme))
                                    )
                                }
                            }
                        }
                    }
                }
            } else {
                // Out of 16-day forecast window OR offline with no cache yet
                HStack(spacing: 10) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 20))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    Text("Dự báo chi tiết từ Open-Meteo hỗ trợ tối đa 16 ngày tới khi có mạng. Lịch Âm & Con Nước vẫn hoạt động 100% ngoại tuyến.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.subtleBentoSurface(for: scheme))
                )
            }
        }
        .padding(16)
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    private func miniStat(icon: String, label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(AppTheme.primaryInk(for: scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.subtleBentoSurface(for: scheme))
        )
    }
}
