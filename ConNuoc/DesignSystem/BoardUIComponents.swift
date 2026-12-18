import SwiftUI
import Combine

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
                .shadow(color: tint.opacity(0.45), radius: 3)
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.linear(duration: 0.95).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

/// BoardUI "Agente pensando" 3x3 pulsing dot-matrix loader for live weather/GPS syncing.
struct BoardThinkingDots: View {
    var tint: Color = AppTheme.oceanBlue
    var dotSize: CGFloat = 4

    @State private var tick: Int = 0

    private let timer = Timer.publish(every: 0.16, on: .main, in: .common).autoconnect()
    private let waveOrder = [0, 1, 2, 5, 8, 7, 6, 3, 4]

    var body: some View {
        let activeIdx = waveOrder[tick % waveOrder.count]
        let prevIdx = waveOrder[(tick + waveOrder.count - 1) % waveOrder.count]

        VStack(spacing: dotSize * 0.65) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: dotSize * 0.65) {
                    ForEach(0..<3, id: \.self) { col in
                        let idx = row * 3 + col
                        let isPeak = idx == activeIdx
                        let isTrail = idx == prevIdx
                        Circle()
                            .fill(isPeak ? AppTheme.primeGreen : tint)
                            .opacity(isPeak ? 1.0 : (isTrail ? 0.62 : 0.22))
                            .scaleEffect(isPeak ? 1.25 : 0.85)
                            .frame(width: dotSize, height: dotSize)
                            .animation(.easeOut(duration: 0.2), value: tick)
                    }
                }
            }
        }
        .onReceive(timer) { _ in
            tick = (tick + 1) % 900
        }
    }
}

/// BoardUI "Tempo" dynamic animated sky backdrop tailored to live WMO weather codes,
/// adding subtle luminous atmosphere behind glassmorphic weather cards.
struct BoardLiveSkyBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    let weatherCode: Int
    let isRough: Bool

    @State private var drift: Bool = false

    private var skyColors: [Color] {
        if weatherCode >= 95 || isRough {
            return [
                Color(red: 0.18, green: 0.25, blue: 0.42).opacity(scheme == .dark ? 0.45 : 0.16),
                Color(red: 0.34, green: 0.22, blue: 0.48).opacity(scheme == .dark ? 0.35 : 0.12)
            ]
        } else if weatherCode >= 51 {
            return [
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.34 : 0.15),
                AppTheme.seaTeal.opacity(scheme == .dark ? 0.24 : 0.10)
            ]
        } else if weatherCode == 0 {
            return [
                Color(red: 1.0, green: 0.78, blue: 0.30).opacity(scheme == .dark ? 0.24 : 0.18),
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.24 : 0.12)
            ]
        } else {
            return [
                AppTheme.oceanBlue.opacity(scheme == .dark ? 0.25 : 0.12),
                AppTheme.primeGreen.opacity(scheme == .dark ? 0.18 : 0.09)
            ]
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: skyColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            Circle()
                .fill(skyColors[0].opacity(0.75))
                .frame(width: 150, height: 150)
                .blur(radius: 36)
                .offset(x: drift ? 58 : -48, y: drift ? -24 : 18)

            Circle()
                .fill(skyColors[1].opacity(0.65))
                .frame(width: 130, height: 130)
                .blur(radius: 32)
                .offset(x: drift ? -54 : 46, y: drift ? 26 : -16)
        }
        .clipped()
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 6.5).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}
