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

    var icon: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .calendar: return "calendar"
        case .spots: return "map.fill"
        case .history: return "fish.fill"
        }
    }
}

/// Dribbble high-contrast dark obsidian floating dock upgraded with iOS 26 Liquid Glass
/// and an inverted white active pill that glides smoothly between tabs.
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
                                Image(systemName: tab.icon)
                                    .font(.system(size: 15, weight: .semibold))
                                if isSelected {
                                    Text(tab.title)
                                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                            }
                            .foregroundStyle(isSelected ? AppTheme.obsidian : Color.white.opacity(0.76))
                            .padding(.horizontal, isSelected ? 14 : 13)
                            .padding(.vertical, 11)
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

                // Separate Floating Quick-Add Trip Glass Button
                Button(action: onAddTrip) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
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
