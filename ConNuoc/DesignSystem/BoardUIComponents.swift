import SwiftUI

/// BoardUI-inspired orbiting luminous ring spinner (replaces plain system ProgressView).
struct BoardOrbitSpinner: View {
    var size: CGFloat = 20
    var tint: Color = AppTheme.oceanBlue

    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.18), lineWidth: max(2, size * 0.13))

            Circle()
                .trim(from: 0.06, to: 0.72)
                .stroke(
                    AngularGradient(
                        colors: [tint.opacity(0.05), tint, AppTheme.primeGreen],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: max(2.2, size * 0.14), lineCap: .round)
                )
                .rotationEffect(.degrees(rotation))
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

/// BoardUI "Agente pensando" 3x3 pulsing dot-matrix loader driven by TimelineView
/// (zero Combine Timer overhead, automatically pauses offscreen!).
struct BoardThinkingDots: View {
    var tint: Color = AppTheme.oceanBlue
    var dotSize: CGFloat = 4

    private let waveOrder = [0, 1, 2, 5, 8, 7, 6, 3, 4]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.16)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 0.16)
            let activeIdx = waveOrder[abs(tick) % waveOrder.count]
            let prevIdx = waveOrder[(abs(tick) + waveOrder.count - 1) % waveOrder.count]

            VStack(spacing: dotSize * 0.65) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: dotSize * 0.65) {
                        ForEach(0..<3, id: \.self) { col in
                            let idx = row * 3 + col
                            let isPeak = idx == activeIdx
                            let isTrail = idx == prevIdx
                            Circle()
                                .fill(isPeak ? AppTheme.primeGreen : tint)
                                .opacity(isPeak ? 1.0 : (isTrail ? 0.60 : 0.20))
                                .scaleEffect(isPeak ? 1.22 : 0.86)
                                .frame(width: dotSize, height: dotSize)
                        }
                    }
                }
            }
        }
    }
}

/// BoardUI "Tempo" dynamic luminous sky backdrop engineered for 120fps scrolling:
/// Uses pure GPU RadialGradients instead of expensive real-time Gaussian `.blur(radius:)`.
struct BoardLiveSkyBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    let weatherCode: Int
    let isRough: Bool

    private var skyColors: [Color] {
        if weatherCode >= 95 || isRough {
            return [
                Color(red: 0.22, green: 0.30, blue: 0.50).opacity(scheme == .dark ? 0.36 : 0.14),
                Color(red: 0.38, green: 0.24, blue: 0.54).opacity(scheme == .dark ? 0.28 : 0.10)
            ]
        } else if weatherCode >= 51 {
            return [
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.30 : 0.13),
                AppTheme.seaTeal.opacity(scheme == .dark ? 0.22 : 0.09)
            ]
        } else if weatherCode == 0 {
            return [
                Color(red: 1.0, green: 0.78, blue: 0.30).opacity(scheme == .dark ? 0.22 : 0.16),
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.22 : 0.10)
            ]
        } else {
            return [
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.22 : 0.11),
                AppTheme.primeGreen.opacity(scheme == .dark ? 0.16 : 0.08)
            ]
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: skyColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [skyColors[0].opacity(0.9), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 190
            )

            RadialGradient(
                colors: [skyColors[1].opacity(0.8), .clear],
                center: .bottomLeading,
                startRadius: 8,
                endRadius: 170
            )
        }
        .clipped()
        .allowsHitTesting(false)
    }
}
