import SwiftUI

enum AppTab: Hashable {
    case home, discover, pantry, guide, favorites
}

struct DiscoverFilter: Equatable {
    var query = ""
    var category: String?
    var quickOnly = false
    var under30Only = false
    var easyOnly = false
    var healthyOnly = false

    var isActive: Bool { self != DiscoverFilter() }
}

/// Navigation state shared between screens.
@MainActor final class AppRouter: ObservableObject {
    @Published var tab: AppTab = .home
    @Published var filter = DiscoverFilter()
    @Published var cooking: Recipe?

    func discover(_ filter: DiscoverFilter = DiscoverFilter()) {
        self.filter = filter
        tab = .discover
    }
}

struct RootView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var notifications: CookingNotificationDelegate
    @StateObject private var router = AppRouter()
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                mainTabs
                    .transition(.opacity)
            } else {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.35)) { hasCompletedOnboarding = true }
                }
                .transition(.opacity)
            }
        }
        .tint(ReceitasTheme.accent)
        .environmentObject(router)
    }

    private var mainTabs: some View {
        TabView(selection: $router.tab) {
            HomeView()
                .tabItem { Label("Início", systemImage: "house.fill") }
                .tag(AppTab.home)
            DiscoverView()
                .tabItem { Label("Descobrir", systemImage: "magnifyingglass") }
                .tag(AppTab.discover)
            PantryView()
                .tabItem { Label("Despensa", systemImage: "basket.fill") }
                .tag(AppTab.pantry)
            GuideTabView()
                .tabItem { Label("Guia", systemImage: "thermometer.medium") }
                .tag(AppTab.guide)
            FavoritesView()
                .tabItem { Label("Favoritos", systemImage: "heart.fill") }
                .tag(AppTab.favorites)
        }
        .fullScreenCover(item: $router.cooking) { recipe in
            CookingModeView(recipe: recipe)
                .environmentObject(store)
                .tint(ReceitasTheme.accent)
        }
        .onAppear { openFromNotification(notifications.openedRecipeID) }
        .onChange(of: notifications.openedRecipeID) { _, recipeID in openFromNotification(recipeID) }
    }

    private func openFromNotification(_ recipeID: String?) {
        guard let recipeID, let recipe = store.repository.recipe(id: recipeID) else { return }
        notifications.openedRecipeID = nil
        router.cooking = recipe
    }
}
