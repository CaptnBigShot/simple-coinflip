import XCTest

// Shared by the iOS and watchOS UI test targets.
final class CoinflipUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testTapShowsResult() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()

        XCTAssertTrue(screen.resultIcon.waitForExistence(timeout: 3))
        XCTAssertTrue(["It's Heads!", "It's Tails!"].contains(screen.resultText.label))
    }

    @MainActor
    func testTalliesAppearAfterSecondFlip() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.resultIcon.waitForExistence(timeout: 3))
        XCTAssertFalse(screen.anyTallyElementExists)

        screen.app.tap()
        XCTAssertTrue(screen.headsCountIcon.waitForExistence(timeout: 5))
        XCTAssertTrue(screen.allTallyElementsExist)
        XCTAssertEqual(screen.tallyTotal, 2)
    }

    /// Rapid taps aren't held up by the flip animation: every tap counts and
    /// the latest result shows. (Reveal timing is covered by CoinRevealTests.)
    @MainActor
    func testQuickTapsAllCount() throws {
        let screen = CoinflipScreen.launch()

        screen.app.doubleTap()

        XCTAssertTrue(screen.resultIcon.waitForExistence(timeout: 3))
        XCTAssertTrue(screen.headsCountIcon.waitForExistence(timeout: 3))
        XCTAssertEqual(screen.tallyTotal, 2)
    }

    @MainActor
    func testSwipeResetsResult() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.resultIcon.waitForExistence(timeout: 3))

        screen.app.swipeUp()
        XCTAssertTrue(screen.waitForResultToClear())
    }

    @MainActor
    func testSwipeResetsTallies() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.resultIcon.waitForExistence(timeout: 3))
        screen.app.tap()
        XCTAssertTrue(screen.headsCountIcon.waitForExistence(timeout: 5))

        screen.app.swipeUp()
        XCTAssertTrue(screen.waitForResultToClear())
        XCTAssertFalse(screen.anyTallyElementExists)
    }
}

/// The app's elements, found by their accessibility identifiers.
@MainActor
private struct CoinflipScreen {
    let app: XCUIApplication

    static func launch() -> CoinflipScreen {
        let app = XCUIApplication()
        app.launch()
        return CoinflipScreen(app: app)
    }

    var resultIcon: XCUIElement { app.staticTexts["CoinflipResultIcon"] }
    var resultText: XCUIElement { app.staticTexts["CoinflipResult"] }
    var headsCountIcon: XCUIElement { app.images["TotalHeadsCountIcon"] }
    var headsCount: XCUIElement { app.staticTexts["TotalHeadsCount"] }
    var tailsCountIcon: XCUIElement { app.images["TotalTailsCountIcon"] }
    var tailsCount: XCUIElement { app.staticTexts["TotalTailsCount"] }

    private var tallyElements: [XCUIElement] { [headsCountIcon, headsCount, tailsCountIcon, tailsCount] }
    var allTallyElementsExist: Bool { tallyElements.allSatisfy(\.exists) }
    var anyTallyElementExists: Bool { tallyElements.contains(where: \.exists) }

    /// Waits for the result text to go blank, as it is after a reset.
    func waitForResultToClear(timeout: TimeInterval = 3) -> Bool {
        let blank = NSPredicate(format: "label MATCHES %@", "^\\s*$")
        let expectation = XCTNSPredicateExpectation(predicate: blank, object: resultText)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    var tallyTotal: Int? {
        guard let heads = Int(headsCount.label), let tails = Int(tailsCount.label) else { return nil }
        return heads + tails
    }
}
