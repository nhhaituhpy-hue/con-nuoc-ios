import SwiftUI

/// Groups adjacent Liquid Glass controls into a unified iOS 26 `GlassEffectContainer`
/// so their refractive edges blend fluidly; falls back gracefully on iOS 17–18.
struct LiquidGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 12, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// Applies true native iOS 26 `.glassEffect()` for floating chrome (buttons, pills, bars, map controls),
/// with a refractive specular frosted-glass fallback for iOS 17–18.
struct LiquidGlassCapsuleModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let tint: Color?
    let interactive: Bool
    let isDarkDock: Bool

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var g = Glass.regular
        if let tint {
            g = g.tint(tint)
        } else if isDarkDock {
            g = g.tint(AppTheme.obsidian.opacity(0.86))
        }
        return interactive ? g.interactive() : g
    }
    #endif

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(resolvedGlass, in: Capsule())
        } else {
            fallbackGlass(content)
        }
        #else
        fallbackGlass(content)
        #endif
    }

    @ViewBuilder
    private func fallbackGlass(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    if isDarkDock {
                        Capsule().fill(AppTheme.obsidian.opacity(0.92))
                    } else {
                        Capsule().fill(.ultraThinMaterial)
                        if let tint {
                            Capsule().fill(tint.opacity(0.22))
                        } else {
                            Capsule().fill(Color.white.opacity(scheme == .dark ? 0.08 : 0.55))
                        }
                    }
                }
            }
            .overlay {
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDarkDock ? 0.22 : (scheme == .dark ? 0.28 : 0.85)),
                                Color.white.opacity(isDarkDock ? 0.05 : 0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color.black.opacity(isDarkDock ? 0.26 : 0.08), radius: isDarkDock ? 18 : 10, y: isDarkDock ? 10 : 4)
    }
}

/// Applies a crisp Bento card surface with subtle frosted translucency and Liquid Glass rim highlights.
struct BentoGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let cornerRadius: CGFloat
    let elevated: Bool

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(elevated ? AppTheme.cardSurface(for: scheme) : AppTheme.subtleBentoSurface(for: scheme))
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(scheme == .dark ? 0.18 : 0.92),
                                Color.white.opacity(scheme == .dark ? 0.04 : 0.25)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(
                color: Color.black.opacity(scheme == .dark ? 0.24 : 0.055),
                radius: elevated ? 16 : 10,
                x: 0,
                y: elevated ? 7 : 4
            )
    }
}

/// Applies native iOS 26 circular `.glassEffect()` for header action buttons (Search, Add, GPS).
struct LiquidGlassCircleModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let tint: Color?
    let interactive: Bool

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var g = Glass.regular
        if let tint {
            g = g.tint(tint)
        }
        return interactive ? g.interactive() : g
    }
    #endif

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(resolvedGlass, in: Circle())
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    Circle().fill(.ultraThinMaterial)
                    Circle().fill(tint?.opacity(0.24) ?? Color.white.opacity(scheme == .dark ? 0.10 : 0.72))
                }
            }
            .overlay {
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(scheme == .dark ? 0.28 : 0.9),
                                Color.white.opacity(0.1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color.black.opacity(0.07), radius: 8, y: 3)
    }
}

extension View {
    func liquidGlassCapsule(tint: Color? = nil, interactive: Bool = true, isDarkDock: Bool = false) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, interactive: interactive, isDarkDock: isDarkDock))
    }

    func liquidGlassCircle(tint: Color? = nil, interactive: Bool = true) -> some View {
        modifier(LiquidGlassCircleModifier(tint: tint, interactive: interactive))
    }

    func bentoGlassCard(cornerRadius: CGFloat = 26, elevated: Bool = true) -> some View {
        modifier(BentoGlassCardModifier(cornerRadius: cornerRadius, elevated: elevated))
    }
}
