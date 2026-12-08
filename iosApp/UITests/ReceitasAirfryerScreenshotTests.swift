import XCTest

final class ReceitasAirfryerScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(skippingOnboarding: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        // A launch argument overrides the stored flag for this run only.
        if skippingOnboarding { app.launchArguments += ["-hasCompletedOnboarding", "YES"] }
        app.launch()
        return app
    }

    func testOnboardingLeadsToHome() {
        let app = launch(skippingOnboarding: false)

        let begin = app.buttons["Vamos começar"]
        XCTAssertTrue(begin.waitForExistence(timeout: 10))
        capture(app, named: "01-onboarding-boas-vindas")
        begin.tap()

        XCTAssertTrue(app.staticTexts["Do que você gosta?"].waitForExistence(timeout: 5))
        app.buttons["Frango"].tap()
        app.buttons["Doces"].tap()
        capture(app, named: "02-onboarding-gostos")
        app.buttons["Continuar"].tap()

        XCTAssertTrue(app.staticTexts["O que tem na sua cozinha?"].waitForExistence(timeout: 5))
        app.buttons["Ovo"].tap()
        app.buttons["Queijo"].tap()
        app.buttons["Tomate"].tap()
        capture(app, named: "03-onboarding-despensa")
        app.buttons["Continuar"].tap()

        XCTAssertTrue(app.staticTexts["Nada passa do ponto"].waitForExistence(timeout: 5))
        capture(app, named: "04-onboarding-avisos")
        app.buttons["Agora não"].tap()

        XCTAssertTrue(app.staticTexts["O que vamos preparar?"].waitForExistence(timeout: 5))
    }

    func testMainTabsScreenshots() {
        let app = launch(skippingOnboarding: true)

        XCTAssertTrue(app.staticTexts["O que vamos preparar?"].waitForExistence(timeout: 10))
        capture(app, named: "05-inicio")

        openTab("Descobrir", in: app)
        XCTAssertTrue(app.textFields["Buscar receita ou ingrediente"].waitForExistence(timeout: 5))
        capture(app, named: "06-descobrir")

        openTab("Despensa", in: app)
        let choose = app.buttons["Escolher ingredientes"]
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        choose.tap()
        for name in ["Ovo", "Queijo", "Frango"] {
            let chip = app.buttons[name].firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 5))
            chip.tap()
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", "Ver ", "receitas")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Combinam com você"].waitForExistence(timeout: 5))
        capture(app, named: "09-despensa")

        openTab("Guia", in: app)
        XCTAssertTrue(app.navigationBars["Quanto tempo?"].waitForExistence(timeout: 5))
        capture(app, named: "10-guia")
    }

    func testRecipeFlowScreenshots() {
        let app = launch(skippingOnboarding: true)
        XCTAssertTrue(app.staticTexts["O que vamos preparar?"].waitForExistence(timeout: 10))

        openTab("Descobrir", in: app)
        let searchField = app.textFields["Buscar receita ou ingrediente"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("batata-doce\n")

        let recipe = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Batata-doce em palitos")).firstMatch
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))
        for _ in 0..<5 where !recipe.isHittable { app.swipeUp() }
        XCTAssertTrue(recipe.isHittable)
        capture(app, named: "11-busca")
        recipe.tap()
        XCTAssertTrue(app.staticTexts["Batata-doce em palitos"].waitForExistence(timeout: 5))
        capture(app, named: "07-receita")

        let startCooking = app.buttons["Começar a cozinhar"]
        XCTAssertTrue(startCooking.waitForExistence(timeout: 5))
        startCooking.tap()
        XCTAssertTrue(app.staticTexts["Passo 1 de 5"].waitForExistence(timeout: 5))
        app.buttons["Próximo"].tap()
        app.buttons["Próximo"].tap()
        let startTimer = app.buttons["Iniciar timer"]
        XCTAssertTrue(startTimer.waitForExistence(timeout: 5))
        startTimer.tap()
        XCTAssertTrue(app.buttons["Pausar"].waitForExistence(timeout: 5))
        capture(app, named: "08-modo-cozinhar")

        app.buttons["Fechar modo cozinhar"].tap()
        XCTAssertTrue(app.buttons["Continuar no passo 3"].waitForExistence(timeout: 5))
    }

    private func openTab(_ name: String, in app: XCUIApplication) {
        let tabBarButton = app.tabBars.buttons[name]
        if tabBarButton.waitForExistence(timeout: 3) {
            tabBarButton.tap()
            return
        }
        // iPad shows a floating tab bar outside the tabBars query.
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    private func capture(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
