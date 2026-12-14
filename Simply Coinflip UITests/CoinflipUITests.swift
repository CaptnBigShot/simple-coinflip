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

        XCTAssertTrue(screen.waitForResult())
        XCTAssertTrue(screen.resultIcon.exists)
    }

    @MainActor
    func testTalliesAppearAfterSecondFlip() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.waitForResult())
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

        XCTAssertTrue(screen.waitForResult())
        XCTAssertTrue(screen.headsCountIcon.waitForExistence(timeout: 3))
        XCTAssertEqual(screen.tallyTotal, 2)
    }

    @MainActor
    func testSwipeResetsResult() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.waitForResult())

        screen.app.swipeUp()
        XCTAssertTrue(screen.waitForResultToClear())
    }

    @MainActor
    func testSwipeResetsTallies() throws {
        let screen = CoinflipScreen.launch()

        screen.app.tap()
        XCTAssertTrue(screen.waitForResult())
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

    /// Waits for the coin to land and the result text to show. The result
    /// icon is no use for this: the idle coin shows one before any flip.
    func waitForResult(timeout: TimeInterval = 10) -> Bool {
        let landed = NSPredicate(format: "label IN %@", ["It's Heads!", "It's Tails!"])
        let expectation = XCTNSPredicateExpectation(predicate: landed, object: resultText)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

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
