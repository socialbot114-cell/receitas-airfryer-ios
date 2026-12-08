import SwiftUI

struct PantryView: View {
    @EnvironmentObject private var store: RecipeStore
    @State private var showPicker = false
    private let resultLimit = 40

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if store.pantry.isEmpty {
                        emptyState
                    } else {
                        selection
                        results
                    }
                }
                .readableWidth(760)
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .background(ReceitasTheme.background.ignoresSafeArea())
            .navigationTitle("Despensa")
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
        .sheet(isPresented: $showPicker) {
            IngredientPickerView().environmentObject(store)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            HStack(spacing: -12) {
                ForEach(["tomate", "ovo", "batata"], id: \.self) { name in
                    RecipeBundleImage(name: "component_ingredient_\(name)")
                        .padding(12)
                        .frame(width: 96, height: 96)
                        .background(ReceitasTheme.tint, in: Circle())
                }
            }
            .accessibilityHidden(true)
            Text("O que tem em casa?")
                .font(ReceitasTheme.serif(.title2))
                .foregroundStyle(ReceitasTheme.ink)
            Text("Marque seus ingredientes e mostramos as receitas que mais combinam, começando pelas que você já pode fazer.")
                .multilineTextAlignment(.center)
                .foregroundStyle(ReceitasTheme.inkSecondary)
            Button("Escolher ingredientes") { showPicker = true }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity, minHeight: 460)
    }

    private var selection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Você tem").font(.headline).foregroundStyle(ReceitasTheme.ink)
                Spacer()
                Button("Limpar") { store.clearPantry() }
                    .font(.subheadline.weight(.semibold))
            }
            FlowLayout(spacing: 8) {
                ForEach(store.pantry.sorted(), id: \.self) { key in
                    Chip(title: PantryCatalog.label(for: key), systemImage: "xmark", isSelected: false) {
                        store.togglePantry(key)
                    }
                    .accessibilityHint("Remove da despensa")
                }
            }
            Button {
                showPicker = true
            } label: {
                Label("Adicionar ingredientes", systemImage: "plus")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(18)
        .cardSurface()
    }

    private var results: some View {
        let matches = store.repository.pantryMatches(store.pantry)
        let complete = matches.filter(\.isComplete).count
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Combinam com você",
                subtitle: complete == 0
                    ? "\(matches.count) receitas usam o que você marcou"
                    : "\(complete) com todos os ingredientes principais"
            )
            LazyVStack(spacing: 10) {
                ForEach(matches.prefix(resultLimit)) { match in
                    PantryMatchRow(match: match)
                }
            }
            Text("Comparamos os ingredientes principais. Sal e água não entram na conta: confira a lista completa na receita.")
                .font(.footnote)
                .foregroundStyle(ReceitasTheme.inkSecondary)
        }
    }
}

private struct PantryMatchRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let match: PantryMatch

    private var summary: String {
        if match.isComplete { return "Você tem tudo" }
        let names = match.missingKeys.prefix(3).map { PantryCatalog.label(for: $0).lowercased() }.joined(separator: ", ")
        let extra = match.missingKeys.count - 3
        return extra > 0 ? "Falta: \(names) e mais \(extra)" : "Falta: \(names)"
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        NavigationLink(value: match.recipe) {
            layout {
                RecipeImage(recipe: match.recipe, height: 84).frame(width: 84)
                VStack(alignment: .leading, spacing: 5) {
                    Text(match.recipe.name)
                        .font(.headline)
                        .foregroundStyle(ReceitasTheme.ink)
                        .multilineTextAlignment(.leading)
                    Label(summary, systemImage: match.isComplete ? "checkmark.circle.fill" : "cart")
                        .labelStyle(CompactLabelStyle())
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(match.isComplete ? ReceitasTheme.herb : ReceitasTheme.ember)
                        .multilineTextAlignment(.leading)
                    RecipeMeta(recipe: match.recipe)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .cardSurface(radius: 20)
        }
        .buttonStyle(.plain)
    }
}

struct IngredientPickerView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(PantryCatalog.groups) { group in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(group.title)
                                .font(ReceitasTheme.serif(.title3))
                                .foregroundStyle(ReceitasTheme.ink)
                            FlowLayout(spacing: 8) {
                                ForEach(group.keys, id: \.self) { key in
                                    let isSelected = store.pantry.contains(key)
                                    Chip(title: PantryCatalog.label(for: key), isSelected: isSelected) {
                                        store.togglePantry(key)
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .background(ReceitasTheme.background.ignoresSafeArea())
            .navigationTitle("Ingredientes")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button(store.pantry.isEmpty ? "Fechar" : "Ver \(store.repository.pantryMatches(store.pantry).count) receitas") {
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.bar)
            }
        }
    }
}
