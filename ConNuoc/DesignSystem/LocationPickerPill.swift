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
                Image(systemName: "location.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AppTheme.primeGreenDeep)

                Text(selectedLocation?.name ?? "Vũng Rô")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.secondaryInk(for: scheme))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .liquidGlassCapsule(interactive: true)
        }
    }
}
