import SwiftUI

/// Hero card modeled directly after the Dribbble "Performance Trends" vertical spectrum wave chart.
/// Visualizes the 24-hour astronomical tide wave with smooth coral -> amber -> emerald bars
/// and supports touch-scrubbing to inspect any half-hour tide height & flow state.
struct TideSpectrumWaveCard: View {
    @Environment(\.colorScheme) private var scheme

    let forecast: DailyTideForecast
    let title: String
    var onDetailTap: (() -> Void)? = nil

    @State private var selectedIndex: Int? = nil

    private var activeSample: TideSample? {
        guard let idx = selectedIndex, forecast.samples.indices.contains(idx) else { return nil }
        return forecast.samples[idx]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top Row: Title + Large Score %
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    Text("\(forecast.lunarDate.fullVietnameseString) • \(forecast.cycleCategory.rawValue)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                    Text("\(forecast.dataSource.rawValue) • Biên độ \(String(format: "%.2fm", forecast.tideRangeMeters))")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(forecast.dataSource == .liveHydrodynamic ? AppTheme.primeGreenDeep : AppTheme.secondaryInk(for: scheme))
                }

                Spacer()

                Button {
                    onDetailTap?()
                } label: {
                    HStack(spacing: 4) {
                        Text("\(forecast.fishingScore)%")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.spectrumColor(for: Double(forecast.fishingScore) / 100.0))
                        if onDetailTap != nil {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            // Hero Figure + Inline Threshold Legend (Exact Dribbble layout)
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                if let sample = activeSample {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(String(format: "%.2fm", sample.heightMeters))
                            .font(.system(size: 38, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(sample.timeLabel)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            Text(sample.flowState.shortLabel)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(AppTheme.spectrumColor(for: sample.activityIndex))
                        }
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(String(format: "%.2fm", forecast.currentHeightMeters))
                            .font(.system(size: 38, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.primaryInk(for: scheme))

                        Text(forecast.currentFlowState.shortLabel)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(AppTheme.color(for: forecast.cycleCategory).opacity(0.16))
                            )
                            .foregroundStyle(AppTheme.color(for: forecast.cycleCategory))
                    }
                }

                Spacer(minLength: 6)

                HStack(spacing: 8) {
                    legendDot(color: AppTheme.coralRed, label: "Ròng")
                    legendDot(color: AppTheme.midAmber, label: "Chuyển")
                    legendDot(color: AppTheme.primeGreen, label: "Giờ vàng")
                }
            }

            // Spectrum Vertical Bar Wave Chart (Single-pass Metal Canvas — zero scroll conflict)
            GeometryReader { geo in
                let samples = forecast.samples
                let maxHeight = max(2.2, forecast.maxHeightMeters + 0.15)
                let minHeight = max(0.0, forecast.minHeightMeters - 0.35)
                let span = max(0.4, maxHeight - minHeight)

                ZStack(alignment: .bottom) {
                    Canvas { context, size in
                        let barCount = max(1, samples.count)
                        let spacing: CGFloat = 2.2
                        let barWidth = max(2.0, (size.width - CGFloat(barCount - 1) * spacing) / CGFloat(barCount))
                        let chartBottom = size.height - 22
                        let maxBarH = max(20, chartBottom - 4)

                        for (idx, sample) in samples.enumerated() {
                            let normH = max(0.16, min(1.0, (sample.heightMeters - minHeight) / span))
                            let isSelected = selectedIndex == sample.id
                            let barH = max(18, maxBarH * normH) * (isSelected ? 1.05 : 1.0)
                            let x = CGFloat(idx) * (barWidth + spacing)
                            let y = chartBottom - barH
                            let rect = CGRect(x: x, y: y, width: barWidth, height: barH)
                            let path = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                            let barColor = AppTheme.spectrumColor(for: sample.activityIndex)
                            let shading = GraphicsContext.Shading.linearGradient(
                                Gradient(colors: [
                                    barColor.opacity(isSelected ? 1.0 : 0.92),
                                    barColor.opacity(isSelected ? 0.55 : 0.24)
                                ]),
                                startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                endPoint: CGPoint(x: rect.midX, y: rect.maxY)
                            )
                            context.fill(path, with: shading)
                        }
                    }

                    // Time Axis Labels embedded cleanly over lower spectrum area
                    HStack {
                        Text("00h")
                        Spacer()
                        Text("06h")
                        Spacer()
                        Text("12h")
                        Spacer()
                        Text("18h")
                        Spacer()
                        Text("24h")
                    }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.75))
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    let x = max(0, min(geo.size.width, location.x))
                    let idx = max(0, min(samples.count - 1, Int((x / max(1, geo.size.width)) * CGFloat(samples.count - 1))))
                    withAnimation(.easeOut(duration: 0.16)) {
                        selectedIndex = (selectedIndex == idx) ? nil : idx
                    }
                }
            }
            .frame(height: 150)

            // Compact Peaks Summary Strip (Đỉnh nước lớn & Chân nước ròng)
            if !forecast.extrema.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(forecast.extrema) { ex in
                            HStack(spacing: 5) {
                                AnimatedMeteoconView(
                                    icon: ex.isHigh ? .tideHigh : .tideLow,
                                    size: 22,
                                    liveAnimated: false
                                )
                                Text("\(ex.title) \(ex.timeString)")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                Text(String(format: "%.1fm", ex.heightMeters))
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule().fill(AppTheme.subtleBentoSurface(for: scheme))
                            )
                        }
                    }
                }
            }
        }
        .padding(18)
        .bentoGlassCard(cornerRadius: 28, elevated: true)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
        }
    }
}
