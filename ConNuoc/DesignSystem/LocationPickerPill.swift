import SwiftUI

/// Sleek Liquid Glass location switcher pill (defaults: Vũng Rô & Đầm Môn + custom locations).
struct LocationPickerPill: View {
    @Environment(\.colorScheme) private var scheme

    let locations: [FishingLocation]
    @Binding var selectedLocation: FishingLocation?
    var onAddLocation: (() -> Void)? = nil

    var body: some View {
        Menu {
            ForEach(locations) { loc in
                Button {
                    selectedLocation = loc
                } label: {
                    HStack {
                        Text("\(loc.name) (\(loc.province))")
                        if selectedLocation?.id == loc.id {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }

            if let onAddLocation {
                Divider()
                Button {
                    onAddLocation()
                } label: {
                    Label("Thêm địa điểm theo dõi mới", systemImage: "plus.circle")
                }
            }
        } label: {
            HStack(spacing: 6) {
                ChromeIconView(icon: .mapPin, size: 17, motion: .sheen)

                Text(selectedLocation?.name ?? "Vũng Rô")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .scrollHeaderCapsule()
        }
    }
}
