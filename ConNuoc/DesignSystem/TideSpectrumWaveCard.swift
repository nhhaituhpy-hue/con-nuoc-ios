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

            // Spectrum Vertical Bar Wave Chart (Interactive Drag Scrub)
            GeometryReader { geo in
                let samples = forecast.samples
                let maxHeight = max(2.2, forecast.maxHeightMeters + 0.15)
                let minHeight = max(0.0, forecast.minHeightMeters - 0.35)
                let span = max(0.4, maxHeight - minHeight)
                let barCount = max(1, samples.count)
                let spacing: CGFloat = 2.2
                let barWidth = max(2.0, (geo.size.width - CGFloat(barCount - 1) * spacing) / CGFloat(barCount))

                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: spacing) {
                        ForEach(samples) { sample in
                            let normH = max(0.16, min(1.0, (sample.heightMeters - minHeight) / span))
                            let isSelected = selectedIndex == sample.id
                            let barColor = AppTheme.spectrumColor(for: sample.activityIndex)

                            RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            barColor.opacity(isSelected ? 1.0 : 0.92),
                                            barColor.opacity(isSelected ? 0.55 : 0.24)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(
                                    width: barWidth,
                                    height: max(18, (geo.size.height - 24) * normH)
                                )
                                .scaleEffect(y: isSelected ? 1.05 : 1.0, anchor: .bottom)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 22)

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
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let x = max(0, min(geo.size.width, value.location.x))
                            let idx = Int((x / max(1, geo.size.width)) * CGFloat(samples.count - 1))
                            if selectedIndex != idx {
                                selectedIndex = max(0, min(samples.count - 1, idx))
                            }
                        }
                        .onEnded { _ in
                            withAnimation(.easeOut(duration: 0.22)) {
                                selectedIndex = nil
                            }
                        }
                )
                .sensoryFeedback(.selection, trigger: selectedIndex)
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
