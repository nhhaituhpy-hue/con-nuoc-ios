import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case dashboard = 0
    case calendar = 1
    case spots = 2
    case history = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Tổng quan"
        case .calendar: return "Lịch câu"
        case .spots: return "Điểm câu"
        case .history: return "Lịch sử"
        }
    }

    var chromeIcon: ChromeIcon {
        switch self {
        case .dashboard: return .gauge
        case .calendar: return .calendarDays
        case .spots: return .map
        case .history: return .fish
        }
    }
}

/// Dribbble high-contrast dark obsidian floating dock upgraded with iOS 26 Liquid Glass
/// and gleaming 3D `withicons-chrome` animated icons.
struct FloatingGlassTabBar: View {
    @Binding var selectedTab: AppTab
    var onAddTrip: () -> Void

    @Namespace private var pillNamespace

    var body: some View {
        LiquidGlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                // Main Dark Liquid Glass Dock
                HStack(spacing: 4) {
                    ForEach(AppTab.allCases) { tab in
                        let isSelected = selectedTab == tab
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                selectedTab = tab
                            }
                        } label: {
                            HStack(spacing: 6) {
                                ChromeIconView(
                                    icon: tab.chromeIcon,
                                    size: isSelected ? 21 : 20,
                                    motion: isSelected ? .sheen : .none
                                )
                                .opacity(isSelected ? 1.0 : 0.82)

                                if isSelected {
                                    Text(tab.title)
                                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AppTheme.obsidian)
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                            }
                            .padding(.horizontal, isSelected ? 13 : 12)
                            .padding(.vertical, 10)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.white)
                                        .matchedGeometryEffect(id: "ActiveTabPill", in: pillNamespace)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .liquidGlassCapsule(interactive: true, isDarkDock: true)

                // Separate Floating Quick-Add Trip Glass Button with 3D Chrome Fishing Rod
                Button(action: onAddTrip) {
                    ChromeIconView(icon: .badgePlus, size: 25, motion: .pulse)
                        .frame(width: 52, height: 52)
                        .liquidGlassCircle(tint: AppTheme.primeGreenDeep, interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tạo chuyến đi câu mới")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
