import SwiftUI

struct GuideTabView: View {
    @EnvironmentObject private var store: RecipeStore

    var body: some View {
        NavigationStack {
            CookingGuideView(items: store.repository.payload.guide)
        }
    }
}

struct CookingGuideView: View {
    let items: [GuideItem]
    @State private var query = ""

    init(items: [GuideItem]) {
        self.items = items
    }

    private var filteredItems: [GuideItem] {
        let needle = query.normalized
        guard !needle.isEmpty else { return items }
        return items.filter { "\($0.name) \($0.cut)".normalized.contains(needle) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12)], spacing: 12) {
                    ForEach(filteredItems, id: \.self) { item in
                        GuideCard(item: item)
                    }
                }
                if !filteredItems.isEmpty {
                    Text("Tempos aproximados. Cada Airfryer aquece de um jeito: confira o ponto antes de servir.")
                        .font(.footnote)
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                }
            }
            .readableWidth()
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .overlay {
            if filteredItems.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .background(ReceitasTheme.background.ignoresSafeArea())
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar alimento")
        .navigationTitle("Quanto tempo?")
    }
}

private struct GuideCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let item: GuideItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(ReceitasTheme.serif(.title3))
                    .foregroundStyle(ReceitasTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.cut)
                    .font(.subheadline)
                    .foregroundStyle(ReceitasTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(spacing: 10))
            layout {
                value("\(item.temperature)°C", caption: "Temperatura", color: ReceitasTheme.ember)
                value(item.time, caption: "Tempo", color: ReceitasTheme.ink)
            }
            Label(item.tip, systemImage: "lightbulb")
                .font(.subheadline)
                .foregroundStyle(ReceitasTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cardSurface(radius: 20)
        .accessibilityElement(children: .combine)
    }

    private func value(_ text: String, caption: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
            Text(caption)
                .font(.caption)
                .foregroundStyle(ReceitasTheme.inkSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ReceitasTheme.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
