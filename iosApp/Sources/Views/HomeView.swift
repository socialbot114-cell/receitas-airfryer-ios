import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showSettings = false
    @State private var today = Date()
    @ScaledMetric(relativeTo: .caption) private var categoryWidth: CGFloat = 86
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Group {
                switch store.catalogState {
                case .failed(let message): CatalogUnavailableView(title: "Catálogo indisponível", message: message, systemImage: "exclamationmark.triangle")
                case .empty: CatalogUnavailableView(title: "Nenhuma receita", message: "O catálogo está vazio.", systemImage: "book.closed")
                case .loaded: content
                }
            }
            // There is no navigation bar here, so keep scrolled text from running under the clock.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(ReceitasTheme.background)
            }
            .background(ReceitasTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(store)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = Date() }
        }
    }

    private var content: some View {
        let highlights = store.repository.dailyHighlights(on: today, where: ComponentArtwork.hasSpecificArtwork)
        let featured = highlights.first
        let quick = store.repository.dailyHighlights(on: today, count: 10) { $0.minutes <= 15 }
        let tastes = store.preferredCategories
        let forYou = tastes.isEmpty
            ? Array(highlights.dropFirst())
            : store.repository.dailyHighlights(on: today, count: 6) { tastes.contains($0.category) }

        return ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                searchShortcut
                if let active = store.activeCooking {
                    ContinueCookingCard(recipe: active.recipe, session: active.session)
                }
                if let featured {
                    FeaturedRecipeCard(recipe: featured, isWide: horizontalSizeClass == .regular)
                }
                categoryStrip
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Prontas em 15 minutos", actionTitle: "Ver todas") {
                        router.discover(DiscoverFilter(quickOnly: true))
                    }
                    RecipeCarousel(recipes: quick)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: tastes.isEmpty ? "Sugestões de hoje" : "Para o seu gosto",
                        subtitle: "Muda todos os dias"
                    )
                    RecipeGrid(recipes: forYou)
                }
                shortcuts
                if !store.recentRecipes.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Vistas recentemente")
                        RecipeCarousel(recipes: store.recentRecipes)
                    }
                }
            }
            .readableWidth()
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: today) {
        case 5..<12: return "Bom dia"
        case 12..<18: return "Boa tarde"
        default: return "Boa noite"
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting.uppercased())
                    .font(.caption.weight(.bold))
                    .kerning(1.2)
                    .foregroundStyle(ReceitasTheme.ember)
                Text("O que vamos preparar?")
                    .font(ReceitasTheme.serif(.largeTitle))
                    .foregroundStyle(ReceitasTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.headline)
                    .foregroundStyle(ReceitasTheme.ink)
                    .frame(width: 44, height: 44)
                    .background(ReceitasTheme.surface, in: Circle())
                    .overlay(Circle().strokeBorder(ReceitasTheme.hairline, lineWidth: 1))
            }
            .accessibilityLabel("Ajustes")
        }
    }

    private var searchShortcut: some View {
        Button {
            router.discover()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(ReceitasTheme.ember).accessibilityHidden(true)
                Text("Busque receita ou ingrediente").foregroundStyle(ReceitasTheme.inkSecondary)
                Spacer(minLength: 0)
            }
            .padding(16)
            .cardSurface(radius: 18)
        }
        .buttonStyle(.plain)
    }

    private var categoryStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Categorias")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(store.repository.categories, id: \.self) { category in
                        Button {
                            router.discover(DiscoverFilter(category: category))
                        } label: {
                            VStack(spacing: 8) {
                                RecipeBundleImage(name: ComponentArtwork.categoryTileArtwork[category] ?? "")
                                    .padding(8)
                                    .frame(width: 76, height: 76)
                                    .background(ReceitasTheme.tint, in: Circle())
                                Text(category)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ReceitasTheme.ink)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(width: min(categoryWidth, 190))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
        }
    }

    private var shortcuts: some View {
        VStack(spacing: 12) {
            shortcut(
                icon: "basket.fill",
                title: "Cozinhe com o que tem",
                detail: store.pantry.isEmpty ? "Marque seus ingredientes" : "\(store.pantry.count) ingredientes marcados"
            ) { router.tab = .pantry }
            shortcut(
                icon: "thermometer.medium",
                title: "Quanto tempo?",
                detail: "Tempo e temperatura de \(store.repository.payload.guide.count) alimentos"
            ) { router.tab = .guide }
        }
    }

    private func shortcut(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.ember)
                    .frame(width: 50, height: 50)
                    .background(ReceitasTheme.tint, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(ReceitasTheme.ink)
                    Text(detail).font(.subheadline).foregroundStyle(ReceitasTheme.inkSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(ReceitasTheme.inkSecondary).accessibilityHidden(true)
            }
            .padding(14)
            .cardSurface(radius: 20)
        }
        .buttonStyle(.plain)
    }
}

private struct FeaturedRecipeCard: View {
    let recipe: Recipe
    let isWide: Bool

    var body: some View {
        NavigationLink(value: recipe) {
            Group {
                if isWide {
                    HStack(spacing: 24) {
                        RecipeImage(recipe: recipe, height: 280).frame(maxWidth: 380)
                        text
                    }
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        RecipeImage(recipe: recipe, height: 220)
                        text
                    }
                }
            }
            .padding(14)
            .cardSurface(radius: 26)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Receita do dia: \(recipe.name), \(recipe.minutes) minutos, \(recipe.temperature) graus")
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RECEITA DO DIA")
                .font(.caption2.weight(.bold))
                .kerning(1.2)
                .foregroundStyle(ReceitasTheme.ember)
            Text(recipe.name)
                .font(ReceitasTheme.serif(.title))
                .foregroundStyle(ReceitasTheme.ink)
                .multilineTextAlignment(.leading)
            Text(recipe.description)
                .font(.subheadline)
                .foregroundStyle(ReceitasTheme.inkSecondary)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
            RecipeMeta(recipe: recipe)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
    }
}

private struct ContinueCookingCard: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var router: AppRouter
    let recipe: Recipe
    let session: CookingSession

    var body: some View {
        HStack(spacing: 4) {
            Button {
                router.cooking = recipe
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(ReceitasTheme.emberFill, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Continuar cozinhando")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ReceitasTheme.ember)
                        Text(recipe.name)
                            .font(.headline)
                            .foregroundStyle(ReceitasTheme.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        status
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            Button {
                CookingTimerNotifier.cancel(recipeID: recipe.id)
                store.clearCookingSession(for: recipe.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(ReceitasTheme.inkSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Encerrar \(recipe.name)")
        }
        .padding(14)
        .cardSurface(radius: 22)
    }

    private var status: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = session.timer.remaining(at: context.date)
            let step = "Passo \(session.stepIndex + 1) de \(recipe.steps.count)"
            Group {
                if session.timer.isRunning && remaining > 0 {
                    Text("\(step) · \(remaining.clockText)")
                } else {
                    Text(step)
                }
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(ReceitasTheme.inkSecondary)
        }
    }
}

extension Int {
    /// Seconds formatted as m:ss.
    var clockText: String { "\(self / 60):\(String(format: "%02d", self % 60))" }
}
