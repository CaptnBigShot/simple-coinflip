import XCTest

// Shared by the iOS and watchOS UI test targets, but only iOS has the match
// screens. They run in the app's debug harness (-MatchHarness), a stand-in
// for Messages, which UI tests can't drive.
#if os(iOS)
final class MatchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testQuickFlipSendsTheResultAtOnce() throws {
        let screen = MatchScreen.launch()

        screen.quickFlipCoin.tap()

        // Sent before the coin lands, so it can't be flipped again in secret.
        XCTAssertEqual(screen.sentCount.label, "1 sent")
        XCTAssertTrue(screen.waitForLabel(of: screen.quickFlipResult, matching: "It's (Heads|Tails)!"))
        XCTAssertEqual(screen.lastCaption.label, screen.quickFlipResult.label)
    }

    @MainActor
    func testFailedQuickFlipResendsTheSameResult() throws {
        let screen = MatchScreen.launch()
        screen.app.switches["HarnessFailNextSend"].switches.firstMatch.tap()

        screen.quickFlipCoin.tap()
        let retry = screen.app.buttons["QuickFlipRetry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 3))
        XCTAssertEqual(screen.sentCount.label, "0 sent")

        retry.tap()
        XCTAssertTrue(screen.waitForLabel(of: screen.quickFlipResult, matching: "It's (Heads|Tails)!"))
        XCTAssertEqual(screen.sentCount.label, "1 sent")
        XCTAssertEqual(screen.lastCaption.label, screen.quickFlipResult.label)
    }

    @MainActor
    func testBestOfThreePlaysToAWinnerAndRematches() throws {
        let screen = MatchScreen.launch()
        screen.compose(title: "What should we eat for dinner?", heads: "Burgers", tails: "Shawarma")

        XCTAssertEqual(screen.lastCaption.label, "What should we eat for dinner?")
        XCTAssertEqual(screen.app.staticTexts["HarnessLastSubcaption"].label, "Burgers 0 – 0 Shawarma")

        screen.openLastBubble()
        XCTAssertEqual(screen.app.staticTexts["MatchTitle"].label, "What should we eat for dinner?")
        let rematch = screen.app.buttons["MatchRematchButton"]
        for _ in 0..<3 where !rematch.exists {
            screen.flip()
            // The score, and Rematch, show once the coin lands.
            XCTAssertTrue(screen.waitForLabel(of: screen.status, matching: "(?!Flipping).*"))
        }
        XCTAssertTrue(rematch.waitForExistence(timeout: 3))
        XCTAssertTrue(screen.waitForLabel(of: screen.status, matching: "(Burgers|Shawarma) wins 2–[01]"))
        XCTAssertTrue(screen.app.staticTexts["MatchRound2"].exists)

        rematch.tap()
        XCTAssertTrue(screen.waitForLabel(of: screen.status, matching: "Best of 3 · first to 2"))
        XCTAssertEqual(screen.app.staticTexts["MatchHeadsScore"].label, "0")
        XCTAssertEqual(screen.app.staticTexts["MatchTailsScore"].label, "0")
        XCTAssertFalse(screen.app.staticTexts["MatchRound1"].exists)
    }

    /// With turns, the starter goes last: Alex (next in the chat) flips first.
    @MainActor
    func testTakeTurnsOnlyLetsThePersonWhoseTurnItIsFlip() throws {
        let screen = MatchScreen.launch()
        screen.compose(title: "Who drives?", whoFlips: "Take Turns")

        screen.openLastBubble()
        XCTAssertFalse(screen.flipButton.isEnabled)
        XCTAssertEqual(screen.flipButton.label, "Not Your Turn")
        XCTAssertTrue(screen.app.buttons["MatchSkipButton"].exists)

        screen.app.buttons["Alex"].tap()
        screen.openLastBubble()
        screen.flip()
        XCTAssertTrue(screen.app.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertTrue(screen.app.staticTexts["MatchRound1"].label.contains("You"))
        XCTAssertTrue(screen.waitForLabel(of: screen.flipButton, matching: "Not Your Turn"))
    }

    @MainActor
    func testCallItNeedsACallBeforeFlipping() throws {
        let screen = MatchScreen.launch()
        screen.compose(title: "Heads or tails?", callsIt: true)

        screen.openLastBubble()
        XCTAssertFalse(screen.flipButton.isEnabled)
        XCTAssertEqual(screen.flipButton.label, "Call a Side First")

        screen.app.buttons["Heads"].tap()
        screen.flip()
        XCTAssertTrue(screen.app.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertEqual(screen.sentCount.label, "2 sent")
    }
}

/// The harness and match screens' elements, found by accessibility identifier.
@MainActor
private struct MatchScreen {
    let app: XCUIApplication

    static func launch() -> MatchScreen {
        let app = XCUIApplication()
        app.launchArguments = ["-MatchHarness"]
        app.launch()
        return MatchScreen(app: app)
    }

    var quickFlipCoin: XCUIElement { app.buttons["QuickFlipCoin"] }
    var quickFlipResult: XCUIElement { app.staticTexts["QuickFlipResult"] }
    var sentCount: XCUIElement { app.staticTexts["HarnessSentCount"] }
    var lastCaption: XCUIElement { app.staticTexts["HarnessLastCaption"] }
    var flipButton: XCUIElement { app.buttons["MatchFlipButton"] }
    var status: XCUIElement { app.staticTexts["MatchStatus"] }

    /// Fills in and sends a new match (best of 3, the composer's default).
    func compose(title: String, heads: String? = nil, tails: String? = nil,
                 whoFlips: String? = nil, callsIt: Bool = false) {
        app.buttons["NewMatchButton"].tap()
        let titleField = app.textFields["ComposerTitle"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 3))
        titleField.tap()
        titleField.typeText(title)
        for (id, name) in [("ComposerHeads", heads), ("ComposerTails", tails)] {
            guard let name else { continue }
            app.textFields[id].tap()
            app.textFields[id].typeText(name)
        }
        if let whoFlips { app.buttons[whoFlips].tap() }
        if callsIt { app.switches["ComposerCallsIt"].switches.firstMatch.tap() }
        app.buttons["ComposerSend"].tap()
        XCTAssertTrue(quickFlipCoin.waitForExistence(timeout: 3))
    }

    func openLastBubble() {
        app.buttons["HarnessOpenBubble"].tap()
        XCTAssertTrue(flipButton.waitForExistence(timeout: 3) || app.buttons["MatchRematchButton"].exists)
    }

    /// Taps Flip once it's enabled: it's disabled while the coin is in the air.
    func flip() {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: flipButton)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 3), .completed)
        flipButton.tap()
    }

    func waitForLabel(of element: XCUIElement, matching pattern: String, timeout: TimeInterval = 3) -> Bool {
        let predicate = NSPredicate(format: "label MATCHES %@", pattern)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
#endif
