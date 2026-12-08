import XCTest
import UserNotifications
@testable import ReceitasAirfryer

final class RecipeFoundationTests: XCTestCase {
    func testNormalizationIgnoresAccentsAndCase() {
        XCTAssertEqual("Limão com Açaí".normalized, "limao com acai")
    }

    func testCookStepRoundTrips() throws {
        let step = CookStep(instruction: "Agite o cesto", minutes: 4)
        let data = try JSONEncoder().encode(step)
        XCTAssertEqual(try JSONDecoder().decode(CookStep.self, from: data), step)
    }

    func testRecipeContractHasThreeHundredCatalogItemsInBundledPayload() throws {
        let url = try XCTUnwrap(RecipeRepository.catalogURL(in: Bundle(for: Self.self)))
        let payload = try JSONDecoder().decode(RecipePayload.self, from: Data(contentsOf: url))
        var seenIDs = Set<String>()
        let uniqueRecipes = payload.recipes.filter { seenIDs.insert($0.id).inserted }
        XCTAssertEqual(uniqueRecipes.count, 300)
        XCTAssertEqual(Set(uniqueRecipes.map(\.id)).count, 300)
        XCTAssertEqual(Set(uniqueRecipes.map { $0.name.normalized }).count, 300)
    }

    func testRepositoryReportsSuccessfulBundledLoad() {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        XCTAssertNil(repository.loadError)
        XCTAssertEqual(repository.payload.recipes.count, 300)
    }

    func testImageCanBeLoadedFromBundledImagesDirectory() {
        XCTAssertNotNil(RecipeBundleImage.load(name: "asset_batata_crocante", bundle: Bundle(for: Self.self)))
    }

    func testAllProvidedComponentArtworkIsBundled() {
        let bundle = Bundle(for: Self.self)
        for assetName in ComponentArtwork.allAssetNames {
            XCTAssertNotNil(RecipeBundleImage.load(name: assetName, bundle: bundle), "Missing component artwork: \(assetName)")
        }
    }

    func testEveryRecipeResolvesToBundledComponentArtwork() throws {
        let bundle = Bundle(for: Self.self)
        let repository = RecipeRepository(bundle: bundle)
        for recipe in repository.payload.recipes {
            let assetName = ComponentArtwork.recipeImageName(for: recipe)
            XCTAssertNotNil(RecipeBundleImage.load(name: assetName, bundle: bundle), "Missing artwork for \(recipe.id): \(assetName)")
        }
    }

    func testRecipesResolveToDishArtworkNotDecorativeAssets() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let salmon = try XCTUnwrap(repository.payload.recipes.first { $0.id == "salmao-ervas" })
        let falafel = try XCTUnwrap(repository.payload.recipes.first { $0.id == "falafel-airfryer" })
        let potatoes = try XCTUnwrap(repository.payload.recipes.first { $0.id == "batata-crocante" })

        XCTAssertEqual(ComponentArtwork.recipeImageName(for: salmon), "component_dish_tilapia")
        XCTAssertEqual(ComponentArtwork.recipeImageName(for: falafel), "component_dish_legumes")
        XCTAssertEqual(ComponentArtwork.recipeImageName(for: potatoes), "component_dish_batata_crocante")
        for recipe in repository.payload.recipes {
            XCTAssertTrue(ComponentArtwork.recipeImageName(for: recipe).hasPrefix("component_dish_"), recipe.id)
        }
    }

    func testDailyHighlightsAreUniqueStableAndRotate() {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let today = Date(timeIntervalSince1970: 1_790_000_000)
        let tomorrow = today.addingTimeInterval(86_400)

        let highlights = repository.dailyHighlights(on: today, calendar: calendar)
        XCTAssertEqual(highlights.count, 6)
        XCTAssertEqual(Set(highlights.map(\.id)).count, 6)
        XCTAssertEqual(highlights.map(\.id), repository.dailyHighlights(on: today.addingTimeInterval(60), calendar: calendar).map(\.id))
        XCTAssertNotEqual(highlights.map(\.id), repository.dailyHighlights(on: tomorrow, calendar: calendar).map(\.id))
    }

    func testHomeHighlightsOnlyUseRecipeSpecificArtwork() {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let highlights = repository.dailyHighlights(where: ComponentArtwork.hasSpecificArtwork)
        XCTAssertEqual(highlights.count, 6)
        XCTAssertTrue(highlights.allSatisfy(ComponentArtwork.hasSpecificArtwork))
    }

    func testCookingGuideIsBundled() {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        XCTAssertEqual(repository.payload.guide.count, 15)
        XCTAssertTrue(repository.payload.guide.allSatisfy { !$0.name.isEmpty && $0.temperature > 0 })
    }

    func testTimerNotificationNamesRecipeAndStep() {
        let content = CookingTimerNotifier.content(recipeName: "Batata crocante", stepNumber: 2)
        XCTAssertEqual(content.title, "Tempo concluído")
        XCTAssertTrue(content.body.contains("Batata crocante"))
        XCTAssertTrue(content.body.contains("passo 2"))
    }

    func testVegetableRecipeIncludesMatchingCarrotArtwork() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let recipe = try XCTUnwrap(repository.payload.recipes.first { $0.id == "legumes-mediterraneos" })
        XCTAssertTrue(ComponentArtwork.ingredientMatches(recipe.ingredients).contains { $0.id == "cenoura" })
    }

    func testSearchNormalizesAccentsAndCombinesFilters() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let fishRecipes = repository.search("LIMÃO", category: "Peixes")
        XCTAssertTrue(fishRecipes.contains { $0.id == "salmao-ervas" })
        XCTAssertTrue(fishRecipes.contains { $0.id == "tilapia-limao" })

        let quickRecipes = repository.search("", quickOnly: true)
        XCTAssertFalse(quickRecipes.isEmpty)
        XCTAssertTrue(quickRecipes.allSatisfy { $0.minutes <= 15 })

        let lighterRecipes = repository.search("", healthyOnly: true)
        XCTAssertFalse(lighterRecipes.isEmpty)
        XCTAssertTrue(lighterRecipes.allSatisfy(\.healthy))
    }

    @MainActor
    func testFavoritesPersistAcrossStoreInstances() throws {
        let suiteName = "RecipeFoundationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let recipe = try XCTUnwrap(repository.payload.recipes.first)
        let store = RecipeStore(defaults: defaults, repository: repository)
        store.toggleFavorite(recipe)
        XCTAssertTrue(store.isFavorite(recipe))

        let restoredStore = RecipeStore(defaults: defaults, repository: repository)
        XCTAssertTrue(restoredStore.isFavorite(recipe))
    }

    func testTimerUsesDeadlineAcrossLongUpdateGap() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CookingTimer(duration: 120)
        timer.start(at: start)

        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(90)), 30)
        XCTAssertTrue(timer.refresh(at: start.addingTimeInterval(121)))
        XCTAssertEqual(timer.remainingSeconds, 0)
        XCTAssertFalse(timer.isRunning)
    }

    func testTimerPauseResumeAndReset() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CookingTimer(duration: 120)
        timer.start(at: start)
        timer.pause(at: start.addingTimeInterval(30))
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(300)), 90)

        timer.start(at: start.addingTimeInterval(300))
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(330)), 60)
        timer.reset()
        XCTAssertEqual(timer.remainingSeconds, 120)
        XCTAssertFalse(timer.isRunning)
    }

    func testCookingTimerRoundTripsItsDeadlineForRestoration() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CookingTimer(duration: 120)
        timer.start(at: start)

        let restored = try JSONDecoder().decode(CookingTimer.self, from: JSONEncoder().encode(timer))
        XCTAssertEqual(restored.remaining(at: start.addingTimeInterval(45)), 75)
        XCTAssertTrue(restored.isRunning)
    }

    @MainActor
    func testCookingSessionPersistsAcrossStoreInstancesAndCanBeCleared() throws {
        let suiteName = "CookingSessionTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let recipe = try XCTUnwrap(repository.payload.recipes.first)
        var timer = CookingTimer(duration: 180)
        timer.start(at: Date(timeIntervalSince1970: 2_000))
        let session = CookingSession(recipeID: recipe.id, stepIndex: 2, timer: timer)

        RecipeStore(defaults: defaults, repository: repository).saveCookingSession(session)
        let restoredStore = RecipeStore(defaults: defaults, repository: repository)
        XCTAssertEqual(restoredStore.cookingSession(for: recipe.id), session)

        restoredStore.clearCookingSession(for: recipe.id)
        XCTAssertNil(RecipeStore(defaults: defaults, repository: repository).cookingSession(for: recipe.id))
    }

    func testCookingTimerNotificationsUseDistinctRecipeIdentifiers() {
        XCTAssertNotEqual(
            CookingTimerNotifier.identifier(for: "batata-crocante"),
            CookingTimerNotifier.identifier(for: "banana-canela")
        )
    }

    func testAddingTimeExtendsRunningAndPausedTimers() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CookingTimer(duration: 120)
        timer.add(seconds: 60, at: start)
        XCTAssertEqual(timer.remainingSeconds, 180)
        XCTAssertFalse(timer.isRunning)

        timer.start(at: start)
        timer.add(seconds: 60, at: start.addingTimeInterval(30))
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(30)), 210)
        XCTAssertTrue(timer.isRunning)
    }

    func testAddingTimeRestartsAFinishedTimer() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CookingTimer(duration: 60)
        timer.start(at: start)
        timer.refresh(at: start.addingTimeInterval(90))

        timer.add(seconds: 60, at: start.addingTimeInterval(90))
        XCTAssertTrue(timer.isRunning)
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(90)), 60)
    }

    func testPantryMatchesPutRecipesWithFewestMissingIngredientsFirst() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        XCTAssertTrue(repository.pantryMatches([]).isEmpty)

        let potato = try XCTUnwrap(repository.recipe(id: "batata-crocante"))
        let matches = repository.pantryMatches(Set(potato.pantryKeys))
        XCTAssertTrue(try XCTUnwrap(matches.first).isComplete)
        XCTAssertTrue(matches.contains { $0.recipe.id == potato.id && $0.isComplete })
        XCTAssertEqual(matches.map(\.missingKeys.count), matches.map(\.missingKeys.count).sorted())
    }

    func testPickerIngredientsExistInTheCatalog() {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let known = Set(repository.payload.recipes.flatMap(\.pantryKeys))
        let offered = PantryCatalog.groups.flatMap(\.keys) + PantryCatalog.starterKeys
        XCTAssertEqual(offered.filter { !known.contains($0) }, [])
    }

    func testSearchMatchesEveryWordAndRanksNameMatchesFirst() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let results = repository.search("limao frango")
        XCTAssertFalse(results.isEmpty)
        XCTAssertTrue(try XCTUnwrap(repository.search("batata").first).name.normalized.contains("batata"))

        let easy = repository.search("", under30Only: true, easyOnly: true)
        XCTAssertFalse(easy.isEmpty)
        XCTAssertTrue(easy.allSatisfy { $0.minutes <= 30 && $0.difficulty == "Fácil" })
    }

    func testNotificationIdentifierMapsBackToTheRecipe() {
        let identifier = CookingTimerNotifier.identifier(for: "quibe")
        XCTAssertEqual(CookingTimerNotifier.recipeID(from: identifier), "quibe")
        XCTAssertNil(CookingTimerNotifier.recipeID(from: "other"))
    }

    @MainActor
    func testActiveCookingAndPreferencesPersist() throws {
        let suiteName = "PreferencesTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        let store = RecipeStore(defaults: defaults, repository: repository)
        store.togglePantry("ovo")
        store.togglePreferredCategory("Doces")
        store.markViewed("quibe")
        store.markViewed("batata-crocante")
        store.markViewed("quibe")
        store.saveCookingSession(CookingSession(recipeID: "quibe", stepIndex: 0, timer: CookingTimer(duration: 60)))

        let restored = RecipeStore(defaults: defaults, repository: repository)
        XCTAssertEqual(restored.pantry, ["ovo"])
        XCTAssertEqual(restored.preferredCategories, ["Doces"])
        XCTAssertEqual(restored.recentRecipeIDs, ["quibe", "batata-crocante"])
        XCTAssertEqual(restored.activeCooking?.recipe.id, "quibe")
    }

    func testCategoryTilesAreDistinctAndBundled() {
        let bundle = Bundle(for: Self.self)
        let repository = RecipeRepository(bundle: bundle)
        let names = repository.categories.compactMap { ComponentArtwork.categoryTileArtwork[$0] }
        XCTAssertEqual(names.count, repository.categories.count)
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertTrue(names.allSatisfy { RecipeBundleImage.load(name: $0, bundle: bundle) != nil })
    }

    func testNameArtworkMatchesWholeWordsOnly() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        for recipe in repository.payload.recipes where recipe.name.normalized.contains("bolonhesa") {
            XCTAssertNotEqual(ComponentArtwork.recipeImageName(for: recipe), "component_dish_bolo", recipe.id)
        }
        let eggplant = repository.payload.recipes.first { $0.name == "Berinjela empanada" }
        XCTAssertEqual(ComponentArtwork.recipeImageName(for: try XCTUnwrap(eggplant)), "component_dish_legumes")
        let wings = try XCTUnwrap(repository.recipe(id: "coxinha-asa"))
        XCTAssertEqual(ComponentArtwork.recipeImageName(for: wings), "component_dish_asas")
    }

    func testTimesAndTurnTagAgreeWithTheInstructions() throws {
        let repository = RecipeRepository(bundle: Bundle(for: Self.self))
        for recipe in repository.payload.recipes {
            XCTAssertEqual(recipe.minutes, recipe.steps.map(\.minutes).reduce(0, +), recipe.id)
        }
        for id in ["bolo-cenoura-chocolate", "brigadeirao-airfryer", "pudim-pao-passas"] {
            XCTAssertFalse(try XCTUnwrap(repository.recipe(id: id)).turn, id)
        }
        for id in ["batata-crocante", "churros-canela", "coxinha-asa"] {
            XCTAssertTrue(try XCTUnwrap(repository.recipe(id: id)).turn, id)
        }
    }

    @MainActor
    func testReviewIsRequestedFromTheSecondRecipeOncePerVersion() throws {
        let suiteName = "ReviewTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = RecipeStore(defaults: defaults, repository: RecipeRepository(bundle: Bundle(for: Self.self)))
        XCTAssertFalse(store.registerCompletion(appVersion: "2.0.0"))
        XCTAssertTrue(store.registerCompletion(appVersion: "2.0.0"))
        XCTAssertFalse(store.registerCompletion(appVersion: "2.0.0"))
        XCTAssertTrue(store.registerCompletion(appVersion: "2.1.0"))
    }
}
