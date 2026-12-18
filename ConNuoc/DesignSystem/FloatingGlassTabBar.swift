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

    var symbolName: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .calendar: return "calendar"
        case .spots: return "map.fill"
        case .history: return "fish.fill"
        }
    }
}

/// Dribbble high-contrast dark obsidian floating dock upgraded with iOS 26 Liquid Glass
/// and crisp Apple SF Symbols with native `.symbolEffect(.bounce)` micro-interactions.
struct FloatingGlassTabBar: View {
    @Binding var selectedTab: AppTab

    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 16, weight: .semibold))
                            .symbolEffect(.bounce.up.byLayer, value: isSelected)

                        if isSelected {
                            Text(tab.title)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .foregroundStyle(isSelected ? AppTheme.obsidian : Color.white.opacity(0.78))
                    .padding(.horizontal, isSelected ? 16 : 15)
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
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
