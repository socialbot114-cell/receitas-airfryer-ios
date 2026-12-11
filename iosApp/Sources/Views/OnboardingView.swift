import SwiftUI
import UIKit

/// Four short steps shown once: welcome, tastes, pantry and timer alerts. Every
/// choice is optional and stays on the device.
struct OnboardingView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let finish: () -> Void
    @State private var page = 0
    private let pageCount = 4

    init(finish: @escaping () -> Void) {
        self.finish = finish
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { proxy in
                ScrollView {
                    Group {
                        switch page {
                        case 0: welcome
                        case 1: tastes
                        case 2: pantry
                        default: alerts
                        }
                    }
                    .readableWidth(600)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                    // iPad has room to center each step vertically.
                    .frame(minHeight: proxy.size.height, alignment: horizontalSizeClass == .regular ? .center : .top)
                }
            }
            .id(page)
            footer
        }
        .background(ReceitasTheme.background.ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            Button {
                go(to: page - 1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 44, height: 44)
            }
            .opacity(page > 0 ? 1 : 0)
            .disabled(page == 0)
            .accessibilityLabel("Voltar")
            .accessibilityHidden(page == 0)

            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? ReceitasTheme.ember : ReceitasTheme.hairline)
                        .frame(width: index == page ? 22 : 7, height: 7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Etapa \(page + 1) de \(pageCount)")
            Spacer()

            Button("Pular", action: finish)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ReceitasTheme.inkSecondary)
                .frame(minWidth: 44, minHeight: 44)
                .opacity(page + 1 < pageCount ? 1 : 0)
                .disabled(page + 1 == pageCount)
                .accessibilityHidden(page + 1 == pageCount)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if page + 1 < pageCount {
                Button(page == 0 ? "Vamos começar" : "Continuar") { go(to: page + 1) }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Ativar avisos do timer") {
                    CookingTimerNotifier.requestAuthorization { _ in finish() }
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Agora não", action: finish)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.inkSecondary)
                    .frame(minHeight: 44)
            }
        }
        .readableWidth(520)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    private func go(to newPage: Int) {
        let target = min(max(0, newPage), pageCount - 1)
        withAnimation(.easeInOut(duration: 0.25)) { page = target }
        UIAccessibility.post(notification: .announcement, argument: "Etapa \(target + 1) de \(pageCount)")
    }

    // MARK: Pages

    private var welcome: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle().fill(ReceitasTheme.tint)
                RecipeBundleImage(name: "component_dish_frango_assado").padding(26)
            }
            .frame(width: 260, height: 260)
            .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("Receitas Airfryer")
                    .font(ReceitasTheme.serif(.largeTitle))
                    .foregroundStyle(ReceitasTheme.ink)
                Text("Mais sabor. Menos complicação.")
                    .font(.title3)
                    .foregroundStyle(ReceitasTheme.inkSecondary)
            }
            .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 18) {
                feature("book.fill", "\(store.repository.payload.recipes.count) receitas offline", "Com ingredientes, passos, tempo e temperatura.")
                feature("basket.fill", "Cozinhe com o que tem", "Marque seus ingredientes e veja o que dá para fazer.")
                feature("timer", "Timer que acompanha você", "Passo a passo na tela, com aviso quando o tempo acaba.")
            }
        }
    }

    private func feature(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(ReceitasTheme.ember)
                .frame(width: 44, height: 44)
                .background(ReceitasTheme.tint, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(ReceitasTheme.ink)
                Text(detail).font(.subheadline).foregroundStyle(ReceitasTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var tastes: some View {
        VStack(alignment: .leading, spacing: 22) {
            title("Do que você gosta?", "Vamos destacar essas receitas no seu início. Escolha quantas quiser.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 150), spacing: 12)], spacing: 12) {
                ForEach(store.repository.categories, id: \.self) { category in
                    tasteTile(category)
                }
            }
        }
    }

    private func tasteTile(_ category: String) -> some View {
        let isSelected = store.preferredCategories.contains(category)
        return Button {
            store.togglePreferredCategory(category)
        } label: {
            VStack(spacing: 8) {
                RecipeBundleImage(name: ComponentArtwork.categoryTileArtwork[category] ?? "")
                    .frame(height: 76)
                Text(category)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(isSelected ? ReceitasTheme.tint : ReceitasTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? ReceitasTheme.ember : ReceitasTheme.hairline, lineWidth: isSelected ? 2 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(ReceitasTheme.ember)
                        .padding(8)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var pantry: some View {
        VStack(alignment: .leading, spacing: 22) {
            title("O que tem na sua cozinha?", "Marque o que costuma ter. Dá para mudar quando quiser na aba Despensa.")
            FlowLayout(spacing: 10) {
                ForEach(PantryCatalog.starterKeys, id: \.self) { key in
                    let isSelected = store.pantry.contains(key)
                    Chip(title: PantryCatalog.label(for: key), systemImage: isSelected ? "checkmark" : "plus", isSelected: isSelected) {
                        store.togglePantry(key)
                    }
                }
            }
            if !store.pantry.isEmpty {
                Label("\(store.repository.pantryMatches(store.pantry).count) receitas combinam com a sua escolha", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.herb)
            }
        }
    }

    private var alerts: some View {
        VStack(spacing: 26) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 64))
                .foregroundStyle(ReceitasTheme.ember)
                .frame(width: 160, height: 160)
                .background(ReceitasTheme.tint, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Nada passa do ponto")
                    .font(ReceitasTheme.serif(.title))
                    .foregroundStyle(ReceitasTheme.ink)
                Text("Com os avisos ligados, o celular chama quando o tempo de um passo acaba, mesmo com a tela bloqueada. Usamos notificações só para o timer.")
                    .foregroundStyle(ReceitasTheme.inkSecondary)
            }
            .multilineTextAlignment(.center)
        }
        .padding(.top, 30)
    }

    private func title(_ text: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(ReceitasTheme.serif(.title))
                .foregroundStyle(ReceitasTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(detail).foregroundStyle(ReceitasTheme.inkSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
