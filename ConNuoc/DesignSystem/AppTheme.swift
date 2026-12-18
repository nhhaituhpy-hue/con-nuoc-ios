import SwiftUI
import UIKit

enum AppTheme {
    // MARK: - Core Dribbble-Inspired Palette

    /// Vibrant positive / prime tide green (#52DF6E)
    static let primeGreen = Color(red: 0.32, green: 0.87, blue: 0.43)
    static let primeGreenDeep = Color(red: 0.14, green: 0.67, blue: 0.31)

    /// Mid-range warm amber (#F3B363)
    static let midAmber = Color(red: 0.95, green: 0.70, blue: 0.39)

    /// Low / caution coral red (#EB5E55)
    static let coralRed = Color(red: 0.92, green: 0.37, blue: 0.33)

    /// Ocean accent blue for marine metrics
    static let oceanBlue = Color(red: 0.14, green: 0.56, blue: 0.94)
    static let seaTeal = Color(red: 0.08, green: 0.72, blue: 0.68)

    /// Signature high-contrast dark obsidian dock & pill (#111315)
    static let obsidian = Color(red: 0.067, green: 0.075, blue: 0.082)

    /// Soft neutral Bento card surface in Light / Dark
    static func cardSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.11, green: 0.13, blue: 0.16)
            : Color.white.opacity(0.92)
    }

    static func subtleBentoSurface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.13, green: 0.15, blue: 0.19)
            : Color(red: 0.96, green: 0.965, blue: 0.972).opacity(0.95)
    }

    static func canvasColor(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.05, green: 0.065, blue: 0.085)
            : Color(red: 0.945, green: 0.95, blue: 0.958)
    }

    static func primaryInk(for scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : obsidian
    }

    static func secondaryInk(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.64) : Color(red: 0.45, green: 0.47, blue: 0.51)
    }

    /// Signature multi-stop Dribbble spectrum gradient (Coral -> Amber -> Prime Green)
    static let spectrumGradient = LinearGradient(
        colors: [coralRed, midAmber, primeGreen],
        startPoint: .leading,
        endPoint: .trailing
    )

    static func spectrumColor(for normalizedValue: Double) -> Color {
        let clamped = max(0, min(1, normalizedValue))
        if clamped < 0.48 {
            let t = clamped / 0.48
            return blend(coralRed, midAmber, fraction: t)
        } else {
            let t = (clamped - 0.48) / 0.52
            return blend(midAmber, primeGreen, fraction: t)
        }
    }

    static func color(for cycle: TideCycleCategory) -> Color {
        switch cycle {
        case .springStrong: return primeGreenDeep
        case .transitional: return midAmber
        case .neapWeak: return coralRed
        }
    }

    static func dotColor(for cycle: TideCycleCategory) -> Color {
        switch cycle {
        case .springStrong: return primeGreen
        case .transitional: return midAmber
        case .neapWeak: return coralRed
        }
    }

    static func color(for safety: FishingWeatherSafety) -> Color {
        switch safety {
        case .ideal: return primeGreen
        case .good: return oceanBlue
        case .caution: return midAmber
        case .rough: return coralRed
        }
    }

    private static func blend(_ a: Color, _ b: Color, fraction: Double) -> Color {
        let f = max(0, min(1, fraction))
        let uiA = UIColor(a)
        let uiB = UIColor(b)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        uiA.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        uiB.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return Color(
            red: Double(r1 + (r2 - r1) * f),
            green: Double(g1 + (g2 - g1) * f),
            blue: Double(b1 + (b2 - b1) * f)
        )
    }
}

/// Diffused sage-mint to warm-sand ambient backdrop inspired by the Dribbble showcase,
/// providing rich light refraction beneath iOS 26 Liquid Glass controls.
struct AmbientOceanBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            AppTheme.canvasColor(for: scheme)
                .ignoresSafeArea()

            if scheme == .light {
                RadialGradient(
                    colors: [
                        Color(red: 0.79, green: 0.89, blue: 0.72).opacity(0.42),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 380
                )
                .ignoresSafeArea()

                RadialGradient(
                    colors: [
                        Color(red: 0.93, green: 0.84, blue: 0.76).opacity(0.45),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 360
                )
                .ignoresSafeArea()

                RadialGradient(
                    colors: [
                        AppTheme.oceanBlue.opacity(0.08),
                        Color.clear
                    ],
                    center: .bottom,
                    startRadius: 20,
                    endRadius: 340
                )
                .ignoresSafeArea()
            } else {
                RadialGradient(
                    colors: [
                        AppTheme.seaTeal.opacity(0.22),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 360
                )
                .ignoresSafeArea()

                RadialGradient(
                    colors: [
                        AppTheme.oceanBlue.opacity(0.18),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 340
                )
                .ignoresSafeArea()
            }
        }
        .drawingGroup()
    }
}
