import SwiftUI

struct RecipeDetailView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var stepBadge: CGFloat = 28
    let recipe: Recipe
    @State private var gathered: Set<Int> = []

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    private var isRegular: Bool { horizontalSizeClass == .regular }

    var body: some View {
        ScrollView {
            Group {
                if isRegular {
                    HStack(alignment: .top, spacing: 24) {
                        intro.frame(maxWidth: 420)
                        VStack(spacing: 18) {
                            ingredients
                            preparation
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 18) {
                        intro
                        ingredients
                        preparation
                    }
                }
            }
            .readableWidth()
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(ReceitasTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Compartilhar receita")
                Button { store.toggleFavorite(recipe) } label: {
                    Image(systemName: store.isFavorite(recipe) ? "heart.fill" : "heart")
                }
                .accessibilityLabel(store.isFavorite(recipe) ? "Remover dos favoritos" : "Adicionar aos favoritos")
            }
        }
        .safeAreaInset(edge: .bottom) { cookBar }
        .sensoryFeedback(.selection, trigger: store.isFavorite(recipe))
        .onAppear { store.markViewed(recipe.id) }
    }

    private var shareText: String {
        let ingredients = recipe.ingredients.map { "• \($0)" }.joined(separator: "\n")
        let steps = recipe.steps.enumerated().map { "\($0.offset + 1). \($0.element.instruction)" }.joined(separator: "\n")
        return "\(recipe.name)\n\(recipe.minutes) min a \(recipe.temperature)°C · \(recipe.servings) porções\n\nIngredientes\n\(ingredients)\n\nModo de preparo\n\(steps)"
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 6) {
                RecipeImage(recipe: recipe, height: isRegular ? 340 : 260, radius: 26)
                if !ComponentArtwork.hasSpecificArtwork(recipe) {
                    Text("Imagem ilustrativa")
                        .font(.caption2)
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            Text(recipe.category.uppercased())
                .font(.caption.weight(.bold))
                .kerning(1.2)
                .foregroundStyle(ReceitasTheme.ember)
            Text(recipe.name)
                .font(ReceitasTheme.serif(.largeTitle))
                .foregroundStyle(ReceitasTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(recipe.description)
                .foregroundStyle(ReceitasTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            stats
            FlowLayout(spacing: 8) {
                tag(recipe.difficulty, systemImage: "chart.bar.fill")
                tag(recipe.preheat ? "Pré-aqueça" : "Sem pré-aquecer", systemImage: "flame.fill")
                if recipe.turn {
                    tag("Vire ou agite", systemImage: "arrow.triangle.2.circlepath")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var stats: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // Four columns get unreadable with large text, so use two rows.
            VStack(spacing: 14) {
                HStack(spacing: 0) { timeStat; divider; temperatureStat }
                HStack(spacing: 0) { servingsStat; divider; caloriesStat }
            }
            .padding(.vertical, 14)
            .cardSurface(radius: 18)
        } else {
            HStack(spacing: 0) {
                timeStat
                divider
                temperatureStat
                divider
                servingsStat
                divider
                caloriesStat
            }
            .padding(.vertical, 14)
            .cardSurface(radius: 18)
        }
    }

    private var timeStat: some View {
        stat("\(recipe.minutes)", unit: "min", label: "Tempo total: \(recipe.minutes) minutos")
    }

    private var temperatureStat: some View {
        stat("\(recipe.temperature)°C", unit: "temperatura", label: "Temperatura: \(recipe.temperature) graus")
    }

    private var servingsStat: some View {
        stat("\(recipe.servings)", unit: "porções", label: "\(recipe.servings) porções")
    }

    private var caloriesStat: some View {
        stat("\(recipe.calories)", unit: "kcal aprox.", label: "Estimativa de \(recipe.calories) quilocalorias")
    }

    private var divider: some View {
        Rectangle().fill(ReceitasTheme.hairline).frame(width: 1, height: 34)
    }

    private func stat(_ value: String, unit: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(ReceitasTheme.ink)
            Text(unit)
                .font(.caption)
                .foregroundStyle(ReceitasTheme.inkSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func tag(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .labelStyle(CompactLabelStyle())
            .font(.footnote.weight(.semibold))
            .foregroundStyle(ReceitasTheme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(ReceitasTheme.tint, in: Capsule())
    }

    private var ingredients: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionHeader(title: "Ingredientes", subtitle: "Toque para marcar o que já separou · \(gathered.count)/\(recipe.ingredients.count)")
                .padding(.bottom, 8)
            ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
                let isGathered = gathered.contains(index)
                Button {
                    if isGathered { gathered.remove(index) } else { gathered.insert(index) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isGathered ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isGathered ? ReceitasTheme.herb : ReceitasTheme.hairline)
                            .accessibilityHidden(true)
                        Text(ingredient)
                            .strikethrough(isGathered)
                            .foregroundStyle(isGathered ? ReceitasTheme.inkSecondary : ReceitasTheme.ink)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if let artwork = ComponentArtwork.ingredient(for: ingredient) {
                            RecipeBundleImage(name: artwork.assetName)
                                .frame(width: 28, height: 28)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isGathered ? .isSelected : [])
                .accessibilityHint(isGathered ? "Toque para desmarcar" : "Toque para marcar como separado")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var preparation: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Modo de preparo")
            ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(ReceitasTheme.ember)
                        .frame(width: stepBadge, height: stepBadge)
                        .background(ReceitasTheme.tint, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.instruction)
                            .foregroundStyle(ReceitasTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if step.minutes > 0 {
                            Label("\(step.minutes) min", systemImage: "timer")
                                .labelStyle(CompactLabelStyle())
                                .font(.caption.weight(.bold))
                                .foregroundStyle(ReceitasTheme.ember)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var cookingActionTitle: String {
        guard let session = store.cookingSession(for: recipe.id),
              recipe.steps.indices.contains(session.stepIndex) else {
            return "Começar a cozinhar"
        }
        return "Continuar no passo \(session.stepIndex + 1)"
    }

    @ViewBuilder private var cookBar: some View {
        if !recipe.steps.isEmpty {
            Button {
                router.cooking = recipe
            } label: {
                Label(cookingActionTitle, systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .readableWidth(520)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }
}
