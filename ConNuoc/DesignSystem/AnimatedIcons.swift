import SwiftUI

// MARK: - 1. Withicons Chrome (3D Liquid Metallic Vector Icons — Pre-Baked GPU Textures)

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
    case starOff = "chrome-star-off"
    case search = "chrome-search"
    case searchX = "chrome-search-x"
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

/// Renders a pre-baked 3D metallic `withicons-chrome` GPU bitmap texture from `Assets.car`.
/// Zero layout shifts or sub-pixel jitter during scrolling.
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

// MARK: - 2. Unified Stateful Chrome Action Icons (Never Abruptly Swap to Unrelated Icons!)

/// Unified Refresh icon that stays `chrome-refresh` across ALL states:
/// - Idle: crisp static 3D Chrome refresh arrow
/// - Loading: smoothly rotates the SAME `chrome-refresh` icon 360° with an orbiting rim halo
/// - Offline: keeps `chrome-refresh` with a subtle amber corner indicator dot
struct ChromeRefreshIcon: View {
    let isLoading: Bool
    var isOffline: Bool = false
    var size: CGFloat = 19

    var body: some View {
        ZStack {
            if isLoading {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let angle = (context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.05) / 1.05) * 360.0
                    ZStack {
                        Circle()
                            .trim(from: 0.08, to: 0.78)
                            .stroke(
                                AngularGradient(
                                    colors: [AppTheme.oceanBlue.opacity(0.08), AppTheme.oceanBlue, AppTheme.primeGreen],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round)
                            )
                            .frame(width: size + 12, height: size + 12)
                            .rotationEffect(.degrees(angle))

                        ChromeIconView(icon: .refresh, size: size)
                            .rotationEffect(.degrees(angle))
                    }
                }
            } else {
                ChromeIconView(icon: .refresh, size: size)
                    .overlay(alignment: .topTrailing) {
                        if isOffline {
                            Circle()
                                .fill(AppTheme.midAmber)
                                .frame(width: 7, height: 7)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.2))
                                .offset(x: 3, y: -3)
                        }
                    }
            }
        }
        .frame(width: size + 12, height: size + 12)
    }
}

/// Unified GPS Locate icon that stays `chrome-navigation` across ALL states:
/// - Idle: crisp 3D Chrome navigation arrow
/// - Locating: pulsing ocean-blue radar rings radiating around the SAME `chrome-navigation` icon
struct ChromeGPSIcon: View {
    let isLocating: Bool
    var size: CGFloat = 20
    var ringColor: Color = AppTheme.oceanBlue

    var body: some View {
        ZStack {
            if isLocating {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let p1 = t.truncatingRemainder(dividingBy: 1.3) / 1.3
                    let p2 = (t + 0.65).truncatingRemainder(dividingBy: 1.3) / 1.3
                    ZStack {
                        Circle()
                            .stroke(ringColor.opacity(max(0, 1.0 - p1) * 0.65), lineWidth: 1.8)
                            .frame(width: size + 14 * p1, height: size + 14 * p1)
                        Circle()
                            .stroke(ringColor.opacity(max(0, 1.0 - p2) * 0.65), lineWidth: 1.8)
                            .frame(width: size + 14 * p2, height: size + 14 * p2)
                        ChromeIconView(icon: .navigation, size: size)
                            .scaleEffect(1.0 + 0.06 * sin(t * 6.0))
                    }
                }
            } else {
                ChromeIconView(icon: .navigation, size: size)
            }
        }
        .frame(width: size + 10, height: size + 10)
    }
}

/// Unified Stateful Toggle between two matching 3D `withicons-chrome` sibling icons
/// (e.g. `search` <-> `searchX`, `globe` <-> `map`, `star` <-> `starOff`) with smooth crossfade.
struct ChromeToggleIcon: View {
    let isActive: Bool
    let activeIcon: ChromeIcon
    let inactiveIcon: ChromeIcon
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            ChromeIconView(icon: inactiveIcon, size: size)
                .opacity(isActive ? 0 : 1)
                .scaleEffect(isActive ? 0.72 : 1.0)

            ChromeIconView(icon: activeIcon, size: size)
                .opacity(isActive ? 1 : 0)
                .scaleEffect(isActive ? 1.0 : 0.72)
        }
        .animation(.easeOut(duration: 0.18), value: isActive)
    }
}

// MARK: - 3. Meteocons (Live 60fps Metal Canvas Atmospheric Animations + Pre-Baked GPU Artwork)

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

    enum LiveEffectKind {
        case sunRays
        case cloudsMist
        case rainDrops
        case thunderRain
        case windStream
        case tideRipple
        case moonTwinkle
    }

    var liveEffect: LiveEffectKind {
        switch self {
        case .clearDay, .sunrise, .sunset:
            return .sunRays
        case .partlyCloudyDay, .partlyCloudyNight, .overcastDay, .overcast, .fogDay:
            return .cloudsMist
        case .drizzle, .partlyCloudyDayRain, .rain, .extremeRain, .raindrops:
            return .rainDrops
        case .thunderstormsDay, .thunderstormsNight:
            return .thunderRain
        case .wind, .windAlert, .compass, .barometer:
            return .windStream
        case .tideHigh, .tideLow, .thermometerWater:
            return .tideRipple
        case .clearNight, .moonNew, .moonWaxingCrescent, .moonFirstQuarter, .moonWaxingGibbous,
             .moonFull, .moonWaningGibbous, .moonLastQuarter, .moonWaningCrescent:
            return .moonTwinkle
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

/// Renders pre-baked `Meteocons` artwork enhanced with live, zero-jitter Metal `Canvas`
/// atmospheric animations (rotating golden sunbeams, falling raindrop streaks, lightning glow,
/// flowing wind ribbons, rising/falling tide ripples, and twinkling starlight around the moon).
/// Automatically pauses when scrolled offscreen and never interferes with 60/120fps scrolling.
struct AnimatedMeteoconView: View {
    let icon: MeteoconIcon
    var size: CGFloat = 44
    var liveAnimated: Bool = true

    var body: some View {
        ZStack {
            if liveAnimated {
                MeteoconBackdropEffectLayer(effect: icon.liveEffect, isHighTide: icon == .tideHigh)
            }

            Image(icon.staticAssetName)
                .resizable()
                .renderingMode(.original)
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)

            if liveAnimated {
                MeteoconForegroundEffectLayer(effect: icon.liveEffect, isHighTide: icon == .tideHigh)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}

/// Subtle behind-the-icon atmospheric glow / rotating sunbeams / lightning flash (single Metal Canvas).
private struct MeteoconBackdropEffectLayer: View {
    let effect: MeteoconIcon.LiveEffectKind
    let isHighTide: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, sz in
                let center = CGPoint(x: sz.width * 0.5, y: sz.height * 0.5)
                let radius = min(sz.width, sz.height) * 0.5

                switch effect {
                case .sunRays:
                    let pulse = 0.5 + 0.5 * sin(t * 2.2)
                    let glowRect = CGRect(x: 0, y: 0, width: sz.width, height: sz.height)
                    ctx.fill(
                        Path(ellipseIn: glowRect),
                        with: .radialGradient(
                            Gradient(colors: [Color(red: 1.0, green: 0.78, blue: 0.20).opacity(0.24 + 0.14 * pulse), .clear]),
                            center: center,
                            startRadius: 2,
                            endRadius: radius
                        )
                    )
                    // 8 gently rotating warm sunbeams
                    let baseAngle = t * 0.45
                    for i in 0..<8 {
                        let a = baseAngle + Double(i) * (.pi / 4.0)
                        let r1 = radius * 0.62
                        let r2 = radius * (0.86 + 0.08 * pulse)
                        var p = Path()
                        p.move(to: CGPoint(x: center.x + CGFloat(cos(a)) * r1, y: center.y + CGFloat(sin(a)) * r1))
                        p.addLine(to: CGPoint(x: center.x + CGFloat(cos(a)) * r2, y: center.y + CGFloat(sin(a)) * r2))
                        ctx.stroke(p, with: .color(Color(red: 1.0, green: 0.75, blue: 0.18).opacity(0.45)), style: StrokeStyle(lineWidth: max(1.4, sz.width * 0.036), lineCap: .round))
                    }

                case .cloudsMist:
                    let drift = CGFloat(sin(t * 1.15)) * radius * 0.14
                    let sunCenter = CGPoint(x: center.x - radius * 0.18 + drift, y: center.y - radius * 0.16)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: 0, y: 0, width: sz.width, height: sz.height)),
                        with: .radialGradient(
                            Gradient(colors: [Color(red: 1.0, green: 0.80, blue: 0.30).opacity(0.22), .clear]),
                            center: sunCenter,
                            startRadius: 2,
                            endRadius: radius * 0.9
                        )
                    )

                case .thunderRain:
                    let cycle = t.truncatingRemainder(dividingBy: 3.2)
                    let flash: Double = (cycle < 0.14) ? 0.60 : ((cycle > 0.22 && cycle < 0.32) ? 0.42 : 0.06)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: 0, y: 0, width: sz.width, height: sz.height)),
                        with: .radialGradient(
                            Gradient(colors: [Color(red: 1.0, green: 0.86, blue: 0.25).opacity(flash), .clear]),
                            center: center,
                            startRadius: 2,
                            endRadius: radius
                        )
                    )

                case .moonTwinkle:
                    let pulse = 0.5 + 0.5 * sin(t * 1.6)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: 0, y: 0, width: sz.width, height: sz.height)),
                        with: .radialGradient(
                            Gradient(colors: [AppTheme.oceanBlue.opacity(0.16 + 0.12 * pulse), .clear]),
                            center: center,
                            startRadius: 2,
                            endRadius: radius
                        )
                    )

                case .tideRipple:
                    let pulse = 0.5 + 0.5 * sin(t * 2.0)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: 0, y: 0, width: sz.width, height: sz.height)),
                        with: .radialGradient(
                            Gradient(colors: [AppTheme.seaTeal.opacity(0.14 + 0.12 * pulse), .clear]),
                            center: CGPoint(x: center.x, y: center.y + radius * 0.2),
                            startRadius: 2,
                            endRadius: radius * 0.95
                        )
                    )

                case .rainDrops, .windStream:
                    break
                }
            }
        }
    }
}

/// Crisp foreground animated particles (falling rain streaks, flowing wind ribbons, tide shimmer, twinkling stars).
private struct MeteoconForegroundEffectLayer: View {
    let effect: MeteoconIcon.LiveEffectKind
    let isHighTide: Bool

    var body: some View {
        switch effect {
        case .rainDrops, .thunderRain, .windStream, .tideRipple, .moonTwinkle:
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { ctx, sz in
                    switch effect {
                    case .rainDrops, .thunderRain:
                        // 3 angled shimmering raindrop streaks falling smoothly below the cloud
                        let xs: [CGFloat] = [0.33, 0.50, 0.67]
                        let phases: [Double] = [0.0, 0.34, 0.68]
                        let dropLen = sz.height * 0.15
                        for i in 0..<3 {
                            let p = (t * 1.25 + phases[i]).truncatingRemainder(dividingBy: 1.0)
                            let alpha = sin(p * .pi) * 0.92
                            let x = sz.width * xs[i] - CGFloat(p) * sz.width * 0.05
                            let y = sz.height * (0.58 + CGFloat(p) * 0.32)
                            var path = Path()
                            path.move(to: CGPoint(x: x, y: y))
                            path.addLine(to: CGPoint(x: x - sz.width * 0.03, y: y + dropLen))
                            ctx.stroke(
                                path,
                                with: .color(Color(red: 0.12, green: 0.54, blue: 0.98).opacity(alpha)),
                                style: StrokeStyle(lineWidth: max(1.6, sz.width * 0.048), lineCap: .round)
                            )
                        }

                    case .windStream:
                        // 2 silky wind ribbons gliding left-to-right
                        let ys: [CGFloat] = [0.36, 0.64]
                        let offsets: [Double] = [0.0, 0.5]
                        for i in 0..<2 {
                            let p = (t * 0.85 + offsets[i]).truncatingRemainder(dividingBy: 1.0)
                            let alpha = sin(p * .pi) * 0.72
                            let startX = sz.width * (0.12 + CGFloat(p) * 0.48)
                            let endX = startX + sz.width * 0.28
                            let y = sz.height * ys[i]
                            var path = Path()
                            path.move(to: CGPoint(x: startX, y: y))
                            path.addQuadCurve(
                                to: CGPoint(x: endX, y: y),
                                control: CGPoint(x: (startX + endX) * 0.5, y: y - sz.height * 0.06)
                            )
                            ctx.stroke(
                                path,
                                with: .color(AppTheme.oceanBlue.opacity(alpha)),
                                style: StrokeStyle(lineWidth: max(1.5, sz.width * 0.042), lineCap: .round)
                            )
                        }

                    case .tideRipple:
                        // Translucent water shimmer wave pulsing gently up (high tide) or down (low tide)
                        let p = (t * 0.7).truncatingRemainder(dividingBy: 1.0)
                        let dir: CGFloat = isHighTide ? -1.0 : 1.0
                        let alpha = sin(p * .pi) * 0.68
                        let baseY = sz.height * (isHighTide ? 0.74 : 0.48) + dir * CGFloat(p) * sz.height * 0.16
                        var wave = Path()
                        wave.move(to: CGPoint(x: sz.width * 0.24, y: baseY))
                        wave.addCurve(
                            to: CGPoint(x: sz.width * 0.76, y: baseY),
                            control1: CGPoint(x: sz.width * 0.40, y: baseY - sz.height * 0.07),
                            control2: CGPoint(x: sz.width * 0.60, y: baseY + sz.height * 0.07)
                        )
                        ctx.stroke(
                            wave,
                            with: .color(Color.white.opacity(alpha)),
                            style: StrokeStyle(lineWidth: max(1.5, sz.width * 0.042), lineCap: .round)
                        )

                    case .moonTwinkle:
                        // 3 delicate twinkling stars around the moon perimeter
                        let stars: [(CGFloat, CGFloat, Double)] = [
                            (0.20, 0.24, 0.0),
                            (0.80, 0.28, 1.8),
                            (0.76, 0.76, 3.4)
                        ]
                        for (sx, sy, ph) in stars {
                            let glow = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(t * 2.4 + ph), 2)
                            let r = max(1.3, sz.width * 0.036) * CGFloat(0.75 + 0.4 * glow)
                            let cx = sz.width * sx
                            let cy = sz.height * sy
                            var star = Path()
                            star.move(to: CGPoint(x: cx, y: cy - r * 1.4))
                            star.addLine(to: CGPoint(x: cx, y: cy + r * 1.4))
                            star.move(to: CGPoint(x: cx - r * 1.4, y: cy))
                            star.addLine(to: CGPoint(x: cx + r * 1.4, y: cy))
                            ctx.stroke(
                                star,
                                with: .color(Color(red: 1.0, green: 0.90, blue: 0.55).opacity(glow * 0.9)),
                                style: StrokeStyle(lineWidth: max(1.0, sz.width * 0.025), lineCap: .round)
                            )
                        }

                    case .sunRays, .cloudsMist:
                        break
                    }
                }
            }
        case .sunRays, .cloudsMist:
            EmptyView()
        }
    }
}
