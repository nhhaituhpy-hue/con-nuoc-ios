import SwiftUI

/// Dribbble-inspired 2x2 Bento KPI Card with large numeric metric, semantic delta pill,
/// sub-caption, and horizontal coral-to-amber-to-green gradient progress bar.
struct BentoMetricCard: View {
    @Environment(\.colorScheme) private var scheme

    let title: String
    let value: String
    let badgeText: String
    let badgeColor: Color
    let badgeDarkText: Bool
    let subtitle: String
    let progress: Double // 0.0 ... 1.0
    let symbolName: String
    let symbolTint: Color

    init(
        title: String,
        value: String,
        badgeText: String,
        badgeColor: Color,
        badgeDarkText: Bool = false,
        subtitle: String,
        progress: Double,
        symbolName: String,
        symbolTint: Color
    ) {
        self.title = title
        self.value = value
        self.badgeText = badgeText
        self.badgeColor = badgeColor
        self.badgeDarkText = badgeDarkText
        self.subtitle = subtitle
        self.progress = max(0, min(1, progress))
        self.symbolName = symbolName
        self.symbolTint = symbolTint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header row: Title + Icon
            HStack(alignment: .center, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 4)

                Image(systemName: symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(symbolTint)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(symbolTint.opacity(0.13))
                    )
            }

            // Big KPI Value + Pill Badge
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(badgeText)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(badgeDarkText ? AppTheme.obsidian : .white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(badgeColor))
                    .lineLimit(1)
            }

            Text(subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                .lineLimit(1)

            // Signature Dribbble Spectrum Progress Bar + %
            HStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(AppTheme.secondaryInk(for: scheme).opacity(0.16))
                            .frame(height: 5)

                        Capsule()
                            .fill(AppTheme.spectrumGradient)
                            .frame(width: max(8, geo.size.width * progress), height: 5)
                    }
                }
                .frame(height: 5)

                Text("\(Int(round(progress * 100)))%")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
            }
        }
        .padding(14)
        .bentoGlassCard(cornerRadius: 24, elevated: true)
    }
}
