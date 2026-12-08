import Foundation
import Combine

struct RecipeRepository {
    let payload: RecipePayload
    let loadError: String?

    init(bundle: Bundle = .main) {
        guard let url = Self.catalogURL(in: bundle) else {
            payload = RecipePayload(recipes: [], guide: [])
            loadError = "O catálogo de receitas não foi encontrado."
            return
        }
        do {
            let decoded = try JSONDecoder().decode(RecipePayload.self, from: Data(contentsOf: url))
            var seenIDs = Set<String>()
            let uniqueRecipes = decoded.recipes.filter { seenIDs.insert($0.id).inserted }
            payload = RecipePayload(recipes: uniqueRecipes, guide: decoded.guide)
            loadError = nil
        } catch {
            payload = RecipePayload(recipes: [], guide: [])
            loadError = "Não foi possível abrir o catálogo de receitas."
        }
    }
    static func catalogURL(in bundle: Bundle) -> URL? {
        bundle.url(forResource: "recipes", withExtension: "json", subdirectory: "Recipes")
            ?? bundle.url(forResource: "recipes", withExtension: "json")
    }

    /// Every word of the query must appear somewhere in the recipe. Recipes whose
    /// name matches come first.
    func search(
        _ query: String,
        category: String? = nil,
        quickOnly: Bool = false,
        healthyOnly: Bool = false,
        under30Only: Bool = false,
        easyOnly: Bool = false
    ) -> [Recipe] {
        let words = query.normalized.split(separator: " ").map(String.init)
        let matches = payload.recipes.filter { recipe in
            guard category == nil || recipe.category == category,
                  !quickOnly || recipe.minutes <= 15,
                  !under30Only || recipe.minutes <= 30,
                  !healthyOnly || recipe.healthy,
                  !easyOnly || recipe.difficulty == "Fácil" else { return false }
            guard !words.isEmpty else { return true }
            let text = ([recipe.name, recipe.category, recipe.mainIngredient] + recipe.ingredients).joined(separator: " ").normalized
            return words.allSatisfy { text.contains($0) }
        }
        guard !words.isEmpty else { return matches }
        let nameMatches: (Recipe) -> Bool = { recipe in
            let name = recipe.name.normalized
            return words.allSatisfy { name.contains($0) }
        }
        return matches.filter(nameMatches) + matches.filter { !nameMatches($0) }
    }

    var categories: [String] {
        Array(Set(payload.recipes.map(\.category))).sorted()
    }

    func recipe(id: String) -> Recipe? {
        payload.recipes.first { $0.id == id }
    }

    /// Every kitchen has these, so they never count as missing.
    private static let assumedPantryKeys: Set<String> = ["sal", "agua"]

    /// Recipes using at least one owned ingredient, fewest missing ingredients first.
    func pantryMatches(_ pantry: Set<String>) -> [PantryMatch] {
        guard !pantry.isEmpty else { return [] }
        let matches: [PantryMatch] = payload.recipes.compactMap { recipe in
            let required = recipe.pantryKeys.filter { !Self.assumedPantryKeys.contains($0) }
            let owned = required.filter { pantry.contains($0) }.count
            guard owned > 0 else { return nil }
            return PantryMatch(recipe: recipe, ownedCount: owned, missingKeys: required.filter { !pantry.contains($0) })
        }
        return matches.sorted { lhs, rhs in
            if lhs.missingKeys.count != rhs.missingKeys.count { return lhs.missingKeys.count < rhs.missingKeys.count }
            if lhs.ownedCount != rhs.ownedCount { return lhs.ownedCount > rhs.ownedCount }
            if lhs.recipe.minutes != rhs.recipe.minutes { return lhs.recipe.minutes < rhs.recipe.minutes }
            return lhs.recipe.name < rhs.recipe.name
        }
    }

    /// Picks recipes spread across the catalog that change once per day, so the
    /// home screen surfaces the whole collection over time.
    func dailyHighlights(on date: Date = Date(), count: Int = 6, calendar: Calendar = .current, where isEligible: (Recipe) -> Bool = { _ in true }) -> [Recipe] {
        let recipes = payload.recipes.filter(isEligible)
        let total = min(count, recipes.count)
        guard total > 0 else { return [] }
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let stride = recipes.count / total
        return (0..<total).map { recipes[(day + $0 * stride) % recipes.count] }
    }
}

enum RecipeCatalogState: Equatable {
    case loaded
    case empty
    case failed(String)
}

@MainActor final class RecipeStore: ObservableObject {
    private enum Key {
        static let favorites = "favoriteRecipeIDs"
        static let sessions = "cookingSessions"
        static let lastCooking = "lastCookingRecipeID"
        static let pantry = "pantryKeys"
        static let tastes = "preferredCategories"
        static let recents = "recentRecipeIDs"
        static let completions = "completedRecipeCount"
        static let reviewVersion = "reviewRequestedVersion"
        static let all = [favorites, sessions, lastCooking, pantry, tastes, recents, completions, reviewVersion]
    }

    @Published private(set) var favorites: Set<String>
    @Published private(set) var cookingSessions: [String: CookingSession]
    @Published private(set) var lastCookingRecipeID: String?
    @Published private(set) var pantry: Set<String>
    @Published private(set) var preferredCategories: Set<String>
    @Published private(set) var recentRecipeIDs: [String]
    let repository: RecipeRepository
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, repository: RecipeRepository = RecipeRepository()) {
        self.defaults = defaults; self.repository = repository
        favorites = Set(defaults.stringArray(forKey: Key.favorites) ?? [])
        if let data = defaults.data(forKey: Key.sessions),
           let savedSessions = try? JSONDecoder().decode([String: CookingSession].self, from: data) {
            cookingSessions = savedSessions
        } else {
            cookingSessions = [:]
        }
        lastCookingRecipeID = defaults.string(forKey: Key.lastCooking)
        pantry = Set(defaults.stringArray(forKey: Key.pantry) ?? [])
        preferredCategories = Set(defaults.stringArray(forKey: Key.tastes) ?? [])
        recentRecipeIDs = defaults.stringArray(forKey: Key.recents) ?? []
    }

    static func eraseAll(in defaults: UserDefaults = .standard) {
        Key.all.forEach { defaults.removeObject(forKey: $0) }
    }

    var catalogState: RecipeCatalogState {
        if let error = repository.loadError { return .failed(error) }
        return repository.payload.recipes.isEmpty ? .empty : .loaded
    }

    func toggleFavorite(_ recipe: Recipe) {
        if favorites.contains(recipe.id) { favorites.remove(recipe.id) } else { favorites.insert(recipe.id) }
        defaults.set(Array(favorites).sorted(), forKey: Key.favorites)
    }
    func isFavorite(_ recipe: Recipe) -> Bool { favorites.contains(recipe.id) }

    var favoriteRecipes: [Recipe] {
        repository.payload.recipes.filter { favorites.contains($0.id) }
    }

    func togglePantry(_ key: String) {
        if pantry.contains(key) { pantry.remove(key) } else { pantry.insert(key) }
        defaults.set(Array(pantry).sorted(), forKey: Key.pantry)
    }

    func clearPantry() {
        pantry = []
        defaults.removeObject(forKey: Key.pantry)
    }

    func togglePreferredCategory(_ category: String) {
        if preferredCategories.contains(category) { preferredCategories.remove(category) } else { preferredCategories.insert(category) }
        defaults.set(Array(preferredCategories).sorted(), forKey: Key.tastes)
    }

    func markViewed(_ recipeID: String) {
        recentRecipeIDs = Array(([recipeID] + recentRecipeIDs.filter { $0 != recipeID }).prefix(10))
        defaults.set(recentRecipeIDs, forKey: Key.recents)
    }

    var recentRecipes: [Recipe] {
        recentRecipeIDs.compactMap { repository.recipe(id: $0) }
    }

    /// Counts a finished recipe and says whether it is a good moment to ask for a
    /// rating: from the second one on, at most once per app version.
    func registerCompletion(appVersion: String) -> Bool {
        let completions = defaults.integer(forKey: Key.completions) + 1
        defaults.set(completions, forKey: Key.completions)
        guard completions >= 2, defaults.string(forKey: Key.reviewVersion) != appVersion else { return false }
        defaults.set(appVersion, forKey: Key.reviewVersion)
        return true
    }

    func cookingSession(for recipeID: String) -> CookingSession? { cookingSessions[recipeID] }

    /// The cooking session the user touched most recently, if any is still open.
    var activeCooking: (recipe: Recipe, session: CookingSession)? {
        let candidates = [lastCookingRecipeID].compactMap { $0 } + cookingSessions.keys.sorted()
        for id in candidates {
            if let session = cookingSessions[id], let recipe = repository.recipe(id: id),
               recipe.steps.indices.contains(session.stepIndex) {
                return (recipe, session)
            }
        }
        return nil
    }

    func saveCookingSession(_ session: CookingSession) {
        cookingSessions[session.recipeID] = session
        lastCookingRecipeID = session.recipeID
        defaults.set(session.recipeID, forKey: Key.lastCooking)
        persistCookingSessions()
    }

    func clearCookingSession(for recipeID: String) {
        cookingSessions.removeValue(forKey: recipeID)
        persistCookingSessions()
    }

    private func persistCookingSessions() {
        guard let data = try? JSONEncoder().encode(cookingSessions) else { return }
        defaults.set(data, forKey: Key.sessions)
    }
}
