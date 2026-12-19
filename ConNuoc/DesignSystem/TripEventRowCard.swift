import SwiftUI

/// Dribbble-inspired event card ("Today" feed):
/// Leading circular catch photo cover (or gleaming 3D Chrome fishing rod badge when no photos),
/// title + location/spot subtitle in the middle, and dark obsidian time pill on the right.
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
        let photos = trip.sortedPhotos
        HStack(spacing: 12) {
            // Left: Actual Catch Photo cover thumbnail when available, otherwise fishing rod badge
            if let coverPhoto = photos.first {
                ZStack(alignment: .bottomTrailing) {
                    CatchThumbnailCircle(photo: coverPhoto, size: 48)
                        .shadow(color: Color.black.opacity(0.12), radius: 4, y: 2)

                    if photos.count > 1 {
                        Text("+\(photos.count - 1)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(AppTheme.obsidian)
                                    .overlay(Capsule().strokeBorder(Color.white, lineWidth: 1))
                            )
                            .offset(x: 4, y: 3)
                    }
                }
                .frame(width: 48, height: 48)
            } else {
                ZStack {
                    Circle()
                        .fill(iconTint.opacity(0.14))
                        .frame(width: 48, height: 48)

                    ChromeIconView(
                        icon: .fishingRod,
                        size: 26,
                        motion: .sheen
                    )
                }
            }

            // Middle: Title + Location/Spot + Secondary Photo Stack (only if multiple photos)
            VStack(alignment: .leading, spacing: 5) {
                Text(trip.title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if photos.count > 1 {
                        HStack(spacing: -7) {
                            ForEach(photos.dropFirst().prefix(2)) { extraPhoto in
                                CatchThumbnailCircle(photo: extraPhoto, size: 20)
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
    let photo: CatchPhoto
    let size: CGFloat

    var body: some View {
        Group {
            if let img = PhotoStorageService.shared.loadThumbnail(for: photo) {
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
