import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var appState = AppState()
    @State private var didSeed = false

    var body: some View {
        // iOS 26 原生 TabView：系统 Liquid Glass 标签栏，渲染由系统优化；
        // 各标签页保持存活，切换时不会重建页面与 @Query。
        TabView(selection: $appState.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                Tab(tab.title, systemImage: tab.icon, value: tab) {
                    page(for: tab)
                        .background { GlassBackground() }
                }
            }
        }
        .tint(Theme.primary)
        .task {
            guard !didSeed else { return }
            didSeed = true
            SeedService.seedIfNeeded(in: modelContext)
        }
    }

    @ViewBuilder
    private func page(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeView()
        case .transactions:
            TransactionListView()
        case .summary:
            AISummaryView()
        }
    }
}
