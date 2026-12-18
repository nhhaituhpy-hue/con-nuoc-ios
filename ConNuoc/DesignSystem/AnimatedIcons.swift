import SwiftUI
import WebKit

// MARK: - 1. Withicons Chrome (3D Liquid Metallic Vector Icons + BoardUI Sheen & Motion)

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

/// Renders an authentic 3D metallic `withicons-chrome` vector icon from Assets.xcassets
/// enhanced with BoardUI-inspired micro-motion and a diagonal liquid-chrome sheen sweep.
struct ChromeIconView: View {
    let icon: ChromeIcon
    var size: CGFloat = 24
    var motion: ChromeIconMotion = .sheen

    @State private var phase: Bool = false
    @State private var sheenOffset: CGFloat = -1.6

    var body: some View {
        Image(icon.rawValue)
            .resizable()
            .renderingMode(.original)
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .overlay {
                if motion == .sheen || motion == .float {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.65), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: geo.size.width * 0.55)
                        .rotationEffect(.degrees(22))
                        .offset(x: sheenOffset * geo.size.width)
                        .blendMode(.screen)
                    }
                    .mask(
                        Image(icon.rawValue)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    )
                    .allowsHitTesting(false)
                }
            }
            .offset(y: motion == .float ? (phase ? -2.2 : 1.8) : 0)
            .scaleEffect(motion == .pulse ? (phase ? 1.08 : 0.96) : 1.0)
            .rotationEffect(.degrees(motion == .wiggle ? (phase ? 6 : -6) : 0))
            .shadow(color: Color.black.opacity(0.14), radius: size > 26 ? 4 : 2, y: 1.5)
            .onAppear {
                startAnimations()
            }
    }

    private func startAnimations() {
        switch motion {
        case .none:
            break
        case .sheen:
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: false).delay(0.4)) {
                sheenOffset = 1.8
            }
        case .float:
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                phase = true
            }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: false).delay(0.6)) {
                sheenOffset = 1.8
            }
        case .pulse:
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                phase = true
            }
        case .wiggle:
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }
}

// MARK: - 2. Meteocons (Real SMIL-Animated Weather, Tide & Moon Phase SVGs)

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

/// Loads bundled Meteocons SMIL SVG markup from app Resources and caches it in memory.
@MainActor
private final class MeteoconSVGCache {
    static let shared = MeteoconSVGCache()
    private var cache: [String: String] = [:]

    func htmlDocument(for icon: MeteoconIcon) -> String? {
        if let cached = cache[icon.rawValue] {
            return cached
        }
        guard let url = Bundle.main.url(forResource: icon.rawValue, withExtension: "svg")
            ?? Bundle.main.url(forResource: icon.rawValue, withExtension: "svg", subdirectory: "Meteocons"),
              let svg = try? String(contentsOf: url, encoding: .utf8)
        else {
            return nil
        }

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width,initial-scale=1.0,maximum-scale=1.0,user-scalable=no">
        <style>
        html,body{margin:0;padding:0;width:100%;height:100%;background:transparent;overflow:hidden;display:flex;align-items:center;justify-content:center;}
        svg{width:100%;height:100%;display:block;}
        </style>
        </head>
        <body>\(svg)</body>
        </html>
        """
        cache[icon.rawValue] = html
        return html
    }
}

/// Transparent, non-interactive WKWebView that plays authentic SMIL-animated Meteocons SVGs at 60/120fps.
private struct LiveSMILWebView: UIViewRepresentable {
    let icon: MeteoconIcon
    @Binding var isReady: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(isReady: $isReady)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.suppressesIncrementalRendering = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.isUserInteractionEnabled = false
        webView.navigationDelegate = context.coordinator
        context.coordinator.loadedIcon = icon.rawValue
        if let html = MeteoconSVGCache.shared.htmlDocument(for: icon) {
            webView.loadHTMLString(html, baseURL: nil)
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.loadedIcon != icon.rawValue {
            context.coordinator.loadedIcon = icon.rawValue
            DispatchQueue.main.async {
                isReady = false
            }
            if let html = MeteoconSVGCache.shared.htmlDocument(for: icon) {
                webView.loadHTMLString(html, baseURL: nil)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var isReady: Bool
        var loadedIcon: String = ""

        init(isReady: Binding<Bool>) {
            _isReady = isReady
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            withAnimation(.easeIn(duration: 0.18)) {
                isReady = true
            }
        }
    }
}

/// Displays a genuine Meteocons weather/tide/moon icon.
/// - `liveAnimated: true` plays the real bundled SMIL SVG animation (spinning sun rays, falling raindrops,
///   oscillating spline tide wave, flashing lightning) with a 0ms static vector underlay so there is zero flicker.
/// - `liveAnimated: false` uses the crisp bundled vector asset with smooth native SwiftUI buoyant float animation
///   for dense scrollable lists (hourly forecast strips, 7-day strip).
struct AnimatedMeteoconView: View {
    let icon: MeteoconIcon
    var size: CGFloat = 44
    var liveAnimated: Bool = true

    @State private var webReady: Bool = false
    @State private var floatUp: Bool = false

    var body: some View {
        ZStack {
            // Instant 0ms static vector underlay (also primary renderer for dense strips)
            Image(icon.staticAssetName)
                .resizable()
                .renderingMode(.original)
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .opacity(liveAnimated && webReady ? 0 : 1)
                .offset(y: !liveAnimated ? (floatUp ? -2.0 : 1.5) : 0)
                .scaleEffect(!liveAnimated ? (floatUp ? 1.04 : 0.98) : 1.0)

            if liveAnimated {
                LiveSMILWebView(icon: icon, isReady: $webReady)
                    .frame(width: size, height: size)
                    .opacity(webReady ? 1 : 0)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            if !liveAnimated {
                withAnimation(.easeInOut(duration: 2.3).repeatForever(autoreverses: true)) {
                    floatUp = true
                }
            }
        }
    }
}
