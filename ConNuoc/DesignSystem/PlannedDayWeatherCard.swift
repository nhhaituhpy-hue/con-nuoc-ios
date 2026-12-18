import SwiftUI

/// Planned-fishing-day Weather & Marine Forecast card powered by:
/// - Open-Meteo (free, accurate, offline-cached up to 16 days)
/// - BoardUI "Tempo" dynamic animated sky atmosphere + BoardOrbitSpinner / BoardThinkingDots
/// - Authentic SMIL-animated Meteocons weather, wind, rain, and tide icons.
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
        ZStack {
            if let day = dailyForecast {
                BoardLiveSkyBackdrop(weatherCode: day.weatherCode, isRough: day.safety == .rough)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            ChromeIconView(icon: .cloudSunRain, size: 19, motion: .sheen)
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
                        HStack(spacing: 6) {
                            BoardThinkingDots(tint: AppTheme.oceanBlue, dotSize: 3.5)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                    } else if let onRefresh {
                        Button(action: onRefresh) {
                            ChromeIconView(
                                icon: isOffline ? .wifiOff : .refresh,
                                size: 17,
                                motion: .none
                            )
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(AppTheme.subtleBentoSurface(for: scheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let day = dailyForecast {
                    // Main Summary Banner with Live SMIL-Animated Meteocon Hero Icon
                    HStack(alignment: .center, spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.white.opacity(scheme == .dark ? 0.10 : 0.72))
                                .frame(width: 60, height: 60)

                            AnimatedMeteoconView(
                                icon: day.weatherInfo.meteocon,
                                size: 54,
                                liveAnimated: true
                            )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("\(Int(round(day.tempMinC)))° – \(Int(round(day.tempMaxC)))°C")
                                    .font(.system(size: 21, weight: .bold, design: .rounded))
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

                    // 3 Marine Metrics Pills with Real Animated Meteocons
                    HStack(spacing: 8) {
                        miniMeteoStat(
                            meteocon: day.windGustsMaxKmh >= 32 ? .windAlert : .wind,
                            label: "Gió \(day.windCompass)",
                            value: "\(Int(round(day.windSpeedMaxKmh))) km/h"
                        )
                        miniMeteoStat(
                            meteocon: .raindrops,
                            label: "Mưa",
                            value: "\(day.precipitationProbabilityMax)%"
                        )
                        miniMeteoStat(
                            meteocon: .tideHigh,
                            label: "Sóng biển",
                            value: day.waveHeightMaxMeters.map { String(format: "%.1fm", $0) } ?? "—"
                        )
                    }

                    // Fishing Safety Advice
                    Text(day.summaryAdvice)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppTheme.color(for: day.safety).opacity(0.13))
                        )

                    // Hourly Timeline for the Planned Fishing Day (Crisp Floating Meteocons)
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

                                        VStack(spacing: 4) {
                                            Text(String(format: "%02dh", pt.hour))
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .foregroundStyle(isInTripWindow ? .white : AppTheme.secondaryInk(for: scheme))

                                            AnimatedMeteoconView(
                                                icon: pt.weatherInfo.meteocon,
                                                size: 30,
                                                liveAnimated: false
                                            )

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
                                        .frame(width: 58)
                                        .padding(.vertical, 9)
                                        .background(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(isInTripWindow ? AppTheme.obsidian : Color.white.opacity(scheme == .dark ? 0.08 : 0.78))
                                        )
                                    }
                                }
                            }
                        }
                    }
                } else {
                    HStack(spacing: 12) {
                        ChromeIconView(icon: .calendarClock, size: 28, motion: .float)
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
        }
        .bentoGlassCard(cornerRadius: 26, elevated: true)
    }

    private func miniMeteoStat(meteocon: MeteoconIcon, label: String, value: String) -> some View {
        HStack(spacing: 6) {
            AnimatedMeteoconView(icon: meteocon, size: 26, liveAnimated: false)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(scheme == .dark ? 0.08 : 0.76))
        )
    }
}
