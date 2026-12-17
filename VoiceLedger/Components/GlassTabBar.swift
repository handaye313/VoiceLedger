import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case transactions
    case summary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .transactions: return "明细"
        case .summary: return "AI汇总"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .transactions: return "list.bullet.rectangle.portrait.fill"
        case .summary: return "sparkles"
        }
    }
}

/// 悬浮玻璃胶囊导航栏。
struct GlassTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        selection = tab
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(selection == tab ? Theme.primary : Theme.secondaryText)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background {
                        if selection == tab {
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(
                                    Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1)
                                )
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
        .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 8)
        .padding(.horizontal, 40)
        .padding(.bottom, 6)
    }
}
