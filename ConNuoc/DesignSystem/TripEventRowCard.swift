import SwiftUI

/// Dribbble-inspired event card ("Today" feed):
/// Circular tinted icon left, title + overlapping catch-photo stack + subtitle middle,
/// and solid high-contrast dark obsidian time pill on the right.
struct TripEventRowCard: View {
    @Environment(\.colorScheme) private var scheme
    let trip: FishingTrip

    private var iconTint: Color {
        let lower = trip.locationName.lowercased()
        if lower.contains("vũng rô") { return AppTheme.oceanBlue }
        if lower.contains("đầm môn") { return AppTheme.seaTeal }
        return AppTheme.primeGreenDeep
    }

    var body: some View {
        HStack(spacing: 12) {
            // Left circular icon or primary catch photo badge
            ZStack {
                Circle()
                    .fill(iconTint.opacity(0.14))
                    .frame(width: 44, height: 44)

                Image(systemName: trip.photos.isEmpty ? "fish.fill" : "camera.macro")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(iconTint)
            }

            // Middle: Title + Overlapping Catch Photo Thumbnails + Summary
            VStack(alignment: .leading, spacing: 5) {
                Text(trip.title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if !trip.sortedPhotos.isEmpty {
                        HStack(spacing: -8) {
                            ForEach(trip.sortedPhotos.prefix(3)) { photo in
                                CatchThumbnailCircle(fileName: photo.thumbnailFileName, size: 22)
                            }
                        }
                    }

                    Text(subtitleLine)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            // Right: Signature Dark Obsidian Pill Timestamp (exact Dribbble motif)
            VStack(alignment: .trailing, spacing: 4) {
                Text(trip.timeRangeText)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(AppTheme.obsidian))

                if trip.totalWeightKg > 0 || trip.catchCount > 0 {
                    Text(trip.catchSummaryText)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primeGreenDeep)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .bentoGlassCard(cornerRadius: 22, elevated: true)
    }

    private var subtitleLine: String {
        if !trip.spotName.isEmpty {
            return "\(trip.locationName) • \(trip.spotName)"
        }
        return "\(trip.locationName) • \(trip.lunarDateSnapshot.isEmpty ? trip.durationText : trip.lunarDateSnapshot)"
    }
}

struct CatchThumbnailCircle: View {
    let fileName: String
    let size: CGFloat

    var body: some View {
        Group {
            if let img = PhotoStorageService.shared.loadThumbnail(named: fileName) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(red: 0.16, green: 0.48, blue: 0.72)
                    Image(systemName: "fish.fill")
                        .font(.system(size: size * 0.42))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(Color.white, lineWidth: 1.5)
        )
    }
}
