import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var appState = AppState()
    @State private var backgroundAnimation = BackgroundAnimationState()
    @State private var didSeed = false

    var body: some View {
        ZStack(alignment: .bottom) {
            GlassBackground()

            Group {
                switch appState.selectedTab {
                case .home:
                    HomeView()
                case .transactions:
                    TransactionListView()
                case .summary:
                    AISummaryView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassTabBar(selection: $appState.selectedTab)
        }
        .environment(backgroundAnimation)
        .task {
            guard !didSeed else { return }
            didSeed = true
            SeedService.seedIfNeeded(in: modelContext)
        }
    }
}
