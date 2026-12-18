import SwiftUI

// MARK: - 1. Withicons Chrome (3D Liquid Metallic Vector Icons — Razor-Sharp 60/120fps)

enum ChromeIcon: String, CaseIterable, Sendable {
    case fishingRod = "chrome-fishing-rod"
    case fish = "chrome-fish"
    case anchor = "chrome-anchor"
    case sailboat = "chrome-sailboat"
    case waves = "chrome-waves"
    case mountain = "chrome-mountain"
    case droplets = "chrome-droplets"
    case flame = "chrome-flame"
    case gauge = "chrome-gauge"
    case calendarDays = "chrome-calendar-days"
    case calendarPlus = "chrome-calendar-plus"
    case calendarClock = "chrome-calendar-clock"
    case map = "chrome-map"
    case mapPin = "chrome-map-pin"
    case mapPinPlus = "chrome-map-pin-plus"
    case mapPinned = "chrome-map-pinned"
    case navigation = "chrome-navigation"
    case compass = "chrome-compass"
    case globe = "chrome-globe"
    case history = "chrome-history"
    case clock = "chrome-clock"
    case camera = "chrome-camera"
    case cameraPlus = "chrome-camera-plus"
    case images = "chrome-images"
    case imageSparkles = "chrome-image-sparkles"
    case sparkles = "chrome-sparkles"
    case star = "chrome-star"
    case search = "chrome-search"
    case refresh = "chrome-refresh"
    case wifiOff = "chrome-wifi-off"
    case trash = "chrome-trash-2"
    case badgePlus = "chrome-badge-plus"
    case arrowUp = "chrome-arrow-up"
    case arrowDown = "chrome-arrow-down"
    case cloudSunRain = "chrome-cloud-sun-rain"
}

enum ChromeIconMotion: Sendable {
    case none
    case sheen
    case float
    case pulse
    case wiggle
}

/// Renders an authentic 3D metallic `withicons-chrome` vector icon from Assets.xcassets.
/// Zero continuous sub-pixel offset/wiggle loops so scrolling at 60Hz/120Hz and
/// iOS 26 Liquid Glass refraction remain 100% rock-steady with zero jitter.
struct ChromeIconView: View {
    let icon: ChromeIcon
    var size: CGFloat = 24
    var motion: ChromeIconMotion = .none

    var body: some View {
        Image(icon.rawValue)
            .resizable()
            .renderingMode(.original)
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}

// MARK: - 2. Meteocons (Rock-Steady Weather, Tide & Moon Icons with Soft Ambient Glow)

enum MeteoconIcon: String, CaseIterable, Sendable {
    case clearDay = "clear-day-fill"
    case clearNight = "clear-night-fill"
    case partlyCloudyDay = "partly-cloudy-day-fill"
    case partlyCloudyNight = "partly-cloudy-night-fill"
    case overcastDay = "overcast-day-fill"
    case overcast = "overcast-fill"
    case fogDay = "fog-day-fill"
    case drizzle = "drizzle-fill"
    case partlyCloudyDayRain = "partly-cloudy-day-rain-fill"
    case rain = "rain-fill"
    case extremeRain = "extreme-rain-fill"
    case thunderstormsDay = "thunderstorms-day-fill"
    case thunderstormsNight = "thunderstorms-night-fill"
    case tideHigh = "tide-high-fill"
    case tideLow = "tide-low-fill"
    case wind = "wind-fill"
    case windAlert = "wind-alert-fill"
    case sunrise = "sunrise-fill"
    case sunset = "sunset-fill"
    case raindrops = "raindrops-fill"
    case compass = "compass-fill"
    case barometer = "barometer-fill"
    case thermometerWater = "thermometer-water-fill"
    case moonNew = "moon-new-fill"
    case moonWaxingCrescent = "moon-waxing-crescent-fill"
    case moonFirstQuarter = "moon-first-quarter-fill"
    case moonWaxingGibbous = "moon-waxing-gibbous-fill"
    case moonFull = "moon-full-fill"
    case moonWaningGibbous = "moon-waning-gibbous-fill"
    case moonLastQuarter = "moon-last-quarter-fill"
    case moonWaningCrescent = "moon-waning-crescent-fill"

    var staticAssetName: String { "mc-\(rawValue)" }

    var haloColor: Color? {
        switch self {
        case .clearDay, .sunrise, .sunset:
            return Color(red: 1.0, green: 0.78, blue: 0.25)
        case .clearNight, .moonNew, .moonWaxingCrescent, .moonFirstQuarter, .moonWaxingGibbous,
             .moonFull, .moonWaningGibbous, .moonLastQuarter, .moonWaningCrescent:
            return AppTheme.oceanBlue
        case .thunderstormsDay, .thunderstormsNight:
            return Color(red: 0.98, green: 0.80, blue: 0.22)
        case .tideHigh, .tideLow:
            return AppTheme.seaTeal
        default:
            return nil
        }
    }

    static func forWMO(code: Int, isNight: Bool) -> MeteoconIcon {
        switch code {
        case 0:
            return isNight ? .clearNight : .clearDay
        case 1, 2:
            return isNight ? .partlyCloudyNight : .partlyCloudyDay
        case 3:
            return isNight ? .overcast : .overcastDay
        case 45, 48:
            return .fogDay
        case 51, 53, 55:
            return .drizzle
        case 61, 80:
            return isNight ? .rain : .partlyCloudyDayRain
        case 63, 81:
            return .rain
        case 65, 82:
            return .extremeRain
        case 95, 96, 99:
            return isNight ? .thunderstormsNight : .thunderstormsDay
        default:
            return isNight ? .partlyCloudyNight : .partlyCloudyDay
        }
    }

    static func forLunarDay(_ day: Int) -> MeteoconIcon {
        switch day {
        case 1, 30: return .moonNew
        case 2...6: return .moonWaxingCrescent
        case 7...9: return .moonFirstQuarter
        case 10...13: return .moonWaxingGibbous
        case 14...16: return .moonFull
        case 17...21: return .moonWaningGibbous
        case 22...24: return .moonLastQuarter
        default: return .moonWaningCrescent
        }
    }
}

/// Renders genuine Meteocons vector artwork from `Assets.car` with a gentle atmospheric glow
/// (zero sub-pixel translation or rotation jitter during 60Hz scrolling).
struct AnimatedMeteoconView: View {
    let icon: MeteoconIcon
    var size: CGFloat = 44
    var liveAnimated: Bool = true

    var body: some View {
        ZStack {
            if liveAnimated, let halo = icon.haloColor {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [halo.opacity(0.24), .clear],
                            center: .center,
                            startRadius: 2,
                            endRadius: size * 0.56
                        )
                    )
            }

            Image(icon.staticAssetName)
                .resizable()
                .renderingMode(.original)
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
    }
}
