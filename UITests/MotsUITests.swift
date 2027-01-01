import XCTest

/// The main paths through the app, on the simulator with the real dictionary:
///     xcodebuild test -project Mots.xcodeproj -scheme Mots -destination 'platform=iOS Simulator,name=iPhone 17'
@MainActor
final class MotsUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: String...) {
        app.launchArguments = arguments
        app.launch()
    }

    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testSearchOpensAWord() {
        launch("-query", "enyorar")
        let hit = button(containing: "enyorar")
        XCTAssertTrue(hit.waitForExistence(timeout: 10))
        hit.tap()
        XCTAssertTrue(app.staticTexts["Translations"].waitForExistence(timeout: 10))
        XCTAssertTrue(button(containing: "mancare").exists)
    }

    func testNoResultsOffersGlosbeAndYourOwnWord() {
        launch("-query", "qqzzxx")
        let add = button(containing: "as your word")
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        // The word's page, in Mots: the Glosbe link next to the button wasn't pressed too.
        XCTAssertTrue(app.staticTexts["Not in the dictionary"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Typed in the editor and never added with the plus button: Done keeps it.
    func testDoneKeepsATranslationStillBeingTyped() {
        let word = "prova\(Int.random(in: 100_000...999_999))"
        launch("-open", "ca:\(word)")
        let add = app.buttons["Add a translation"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let field = app.textFields["Add a translation"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("mezza parola")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(button(containing: "mezza parola").waitForExistence(timeout: 5))

        // And it's there after starting again.
        app.terminate()
        launch("-query", word)
        XCTAssertTrue(button(containing: "mezza parola").waitForExistence(timeout: 10))
    }

    func testAboutShowsTheVersion() {
        launch()
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        app.buttons["About Mots"].tap()
        let version = app.staticTexts["Version"]
        for _ in 0..<5 where !version.exists { app.swipeUp() }
        XCTAssertTrue(version.exists)
    }
}
