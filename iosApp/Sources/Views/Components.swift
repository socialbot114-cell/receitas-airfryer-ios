import SwiftUI
import UIKit

// MARK: - Surfaces and buttons

struct CardSurface: ViewModifier {
    var radius: CGFloat = ReceitasTheme.cardRadius

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(ReceitasTheme.surface, in: shape)
            .overlay(shape.strokeBorder(ReceitasTheme.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(0.05), radius: 14, y: 6)
    }
}

extension View {
    func cardSurface(radius: CGFloat = ReceitasTheme.cardRadius) -> some View {
        modifier(CardSurface(radius: radius))
    }

    /// Centers scrolling content and keeps it readable on iPad.
    func readableWidth(_ width: CGFloat = ReceitasTheme.contentMaxWidth) -> some View {
        frame(maxWidth: width, alignment: .leading).frame(maxWidth: .infinity)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 12)
            .background(ReceitasTheme.emberFill, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(ReceitasTheme.ink)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 12)
            .background(ReceitasTheme.tint, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Chip: View {
    let title: String
    var systemImage: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage).font(.footnote.weight(.semibold)).accessibilityHidden(true)
                }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(isSelected ? .white : ReceitasTheme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? ReceitasTheme.emberFill : ReceitasTheme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? .clear : ReceitasTheme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SectionHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    var subtitle: String?
    var actionTitle: String?
    var action: (() -> Void)?

    init(title: String, subtitle: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        // With large text the action goes below the title instead of squeezing it.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(ReceitasTheme.serif(.title2))
                    .foregroundStyle(ReceitasTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.ember)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }
}

// MARK: - Recipe imagery

struct RecipeBundleImage: View {
    let name: String

    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        Group {
            if let image = Self.load(name: name) {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "fork.knife")
                    .font(.largeTitle)
                    .foregroundStyle(ReceitasTheme.ember)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // Every use is decorative: the text beside it already names the recipe or category.
        .accessibilityHidden(true)
    }

    static func load(name: String, bundle: Bundle = .main) -> UIImage? {
        let key = "\(bundle.bundlePath)/\(name)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        var result = UIImage(named: name, in: bundle, compatibleWith: nil)
        if result == nil {
            for fileExtension in ["png", "jpg", "jpeg"] {
                let url = bundle.url(forResource: name, withExtension: fileExtension, subdirectory: "Images")
                    ?? bundle.url(forResource: name, withExtension: fileExtension)
                if let url, let image = UIImage(contentsOfFile: url.path) {
                    result = image
                    break
                }
            }
        }
        if let result { cache.setObject(result, forKey: key) }
        return result
    }
}

/// Dish artwork on a soft tinted backdrop.
struct RecipeImage: View {
    let recipe: Recipe
    var height: CGFloat = 140
    var radius: CGFloat = 16

    var body: some View {
        RecipeBundleImage(name: ComponentArtwork.recipeImageName(for: recipe))
            .padding(height * 0.05)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(ReceitasTheme.tint)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Recipe cards

struct FavoriteButton: View {
    @EnvironmentObject private var store: RecipeStore
    let recipe: Recipe

    var body: some View {
        let isFavorite = store.isFavorite(recipe)
        Button {
            store.toggleFavorite(recipe)
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isFavorite ? ReceitasTheme.ember : ReceitasTheme.inkSecondary)
                .frame(width: 34, height: 34)
                .background(ReceitasTheme.surface.opacity(0.94), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isFavorite)
        .accessibilityLabel(isFavorite ? "Remover \(recipe.name) dos favoritos" : "Salvar \(recipe.name) nos favoritos")
    }
}

struct RecipeMeta: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let recipe: Recipe

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Label("\(recipe.minutes) min", systemImage: "clock")
            Label("\(recipe.temperature)°C", systemImage: "thermometer.medium")
        }
        .labelStyle(CompactLabelStyle())
        .font(.footnote.weight(.medium))
        .foregroundStyle(ReceitasTheme.inkSecondary)
        // Wrap instead of truncating: a cut-off "190°C" hides the one number a cook needs.
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

struct RecipeCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let recipe: Recipe
    var imageHeight: CGFloat = 140

    init(recipe: Recipe, imageHeight: CGFloat = 140) {
        self.recipe = recipe
        self.imageHeight = imageHeight
    }
    var body: some View {
        NavigationLink(value: recipe) {
            VStack(alignment: .leading, spacing: 8) {
                RecipeImage(recipe: recipe, height: imageHeight)
                Text(recipe.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ReceitasTheme.ink)
                    .multilineTextAlignment(.leading)
                    // Standard text reserves two lines so cards in a row stay the same height.
                    // Large text may use up to four lines.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2, reservesSpace: !dynamicTypeSize.isAccessibilitySize)
                    // Take the height the lines need, so large text is never cut off.
                    .fixedSize(horizontal: false, vertical: true)
                RecipeMeta(recipe: recipe)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(recipe.name), \(recipe.minutes) minutos, \(recipe.temperature) graus")
        .overlay(alignment: .topTrailing) {
            FavoriteButton(recipe: recipe).padding(10)
        }
    }
}

struct RecipeGrid: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let recipes: [Recipe]

    init(recipes: [Recipe]) {
        self.recipes = recipes
    }

    var body: some View {
        let isRegular = horizontalSizeClass == .regular
        // Large text needs the whole row on iPhone.
        let minimum: CGFloat = dynamicTypeSize.isAccessibilitySize ? 300 : (isRegular ? 220 : 150)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimum), spacing: 14)], spacing: 14) {
            ForEach(recipes) { recipe in
                RecipeCard(recipe: recipe, imageHeight: isRegular ? 180 : 128)
            }
        }
    }
}

/// Horizontal strip of compact cards.
struct RecipeCarousel: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let recipes: [Recipe]

    init(recipes: [Recipe]) {
        self.recipes = recipes
    }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(recipes) { recipe in
                    RecipeCard(recipe: recipe, imageHeight: 118).frame(width: dynamicTypeSize.isAccessibilitySize ? 260 : 168)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }
}

struct CatalogUnavailableView: View {
    let title: String
    let message: String
    let systemImage: String

    var body: some View {
        ContentUnavailableView(title, systemImage: systemImage, description: Text(message))
    }
}

// MARK: - Layout

/// Places views left to right and wraps to a new line when the row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, maxWidth: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, maxWidth: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = fittedSize(subviews[index], maxWidth: bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func fittedSize(_ subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = fittedSize(subviews[index], maxWidth: maxWidth)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > maxWidth, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
