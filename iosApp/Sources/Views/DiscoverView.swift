import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        NavigationStack {
            Group {
                if case .failed(let message) = store.catalogState {
                    CatalogUnavailableView(title: "Catálogo indisponível", message: message, systemImage: "exclamationmark.triangle")
                } else {
                    content
                }
            }
            .background(ReceitasTheme.background.ignoresSafeArea())
            .navigationTitle("Descobrir")
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
    }

    private var results: [Recipe] {
        let filter = router.filter
        return store.repository.search(
            filter.query,
            category: filter.category,
            quickOnly: filter.quickOnly,
            healthyOnly: filter.healthyOnly,
            under30Only: filter.under30Only,
            easyOnly: filter.easyOnly
        )
    }

    private var content: some View {
        let matches = results
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                searchField
                chipRow {
                    Chip(title: "Todas", isSelected: router.filter.category == nil) { router.filter.category = nil }
                    ForEach(store.repository.categories, id: \.self) { category in
                        Chip(title: category, isSelected: router.filter.category == category) {
                            router.filter.category = router.filter.category == category ? nil : category
                        }
                    }
                }
                chipRow {
                    Chip(title: "Até 15 min", systemImage: "bolt.fill", isSelected: router.filter.quickOnly) { router.filter.quickOnly.toggle() }
                    Chip(title: "Até 30 min", systemImage: "clock", isSelected: router.filter.under30Only) { router.filter.under30Only.toggle() }
                    Chip(title: "Fácil", systemImage: "hand.thumbsup", isSelected: router.filter.easyOnly) { router.filter.easyOnly.toggle() }
                    Chip(title: "Mais leves", systemImage: "leaf", isSelected: router.filter.healthyOnly) { router.filter.healthyOnly.toggle() }
                }

                HStack {
                    Text(matches.count == 1 ? "1 receita" : "\(matches.count) receitas")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                    Spacer()
                    if router.filter.isActive {
                        Button("Limpar filtros") { router.filter = DiscoverFilter() }
                            .font(.subheadline.weight(.semibold))
                    }
                }

                if matches.isEmpty {
                    ContentUnavailableView("Nenhum resultado", systemImage: "magnifyingglass", description: Text("Tente outro ingrediente ou remova um filtro."))
                        .frame(maxWidth: .infinity, minHeight: 240)
                } else {
                    RecipeGrid(recipes: matches)
                }
            }
            .readableWidth()
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ReceitasTheme.ember)
                .accessibilityHidden(true)
            TextField("", text: $router.filter.query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel("Buscar receita ou ingrediente")
                // The system placeholder is too faint on white, so draw it in the theme color.
                .overlay(alignment: .leading) {
                    if router.filter.query.isEmpty {
                        Text("Buscar receita ou ingrediente")
                            .foregroundStyle(ReceitasTheme.inkSecondary)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            if !router.filter.query.isEmpty {
                Button { router.filter.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(ReceitasTheme.inkSecondary)
                }
                .accessibilityLabel("Limpar busca")
            }
        }
        .padding(15)
        .cardSurface(radius: 18)
    }

    private func chipRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8, content: content)
                .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }
}
