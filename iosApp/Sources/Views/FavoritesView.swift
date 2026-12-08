import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        NavigationStack {
            let favorites = store.favoriteRecipes
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if case .failed(let message) = store.catalogState {
                        CatalogUnavailableView(title: "Catálogo indisponível", message: message, systemImage: "exclamationmark.triangle")
                    } else if favorites.isEmpty {
                        emptyState
                    } else {
                        Text(favorites.count == 1 ? "1 receita guardada" : "\(favorites.count) receitas guardadas")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ReceitasTheme.inkSecondary)
                        RecipeGrid(recipes: favorites)
                    }
                }
                .readableWidth()
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .background(ReceitasTheme.background.ignoresSafeArea())
            .navigationTitle("Favoritos")
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "heart")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(ReceitasTheme.ember)
                .frame(width: 132, height: 132)
                .background(ReceitasTheme.tint, in: Circle())
                .accessibilityHidden(true)
            Text("Sua coleção começa aqui")
                .font(ReceitasTheme.serif(.title2))
                .foregroundStyle(ReceitasTheme.ink)
            Text("Toque no coração de uma receita para guardar suas favoritas.")
                .multilineTextAlignment(.center)
                .foregroundStyle(ReceitasTheme.inkSecondary)
            Button("Explorar receitas") { router.discover() }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, minHeight: 460)
    }
}
