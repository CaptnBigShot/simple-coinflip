import XCTest

// Shared by the iOS and watchOS UI test targets, but only iOS has the match
// screens. They run in the app's debug harness (-MatchHarness): a stand-in
// for Messages with two people's phones, You and Alex, sharing one chat.
#if os(iOS)
final class MatchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testQuickFlipSendsTheResultAtOnce() throws {
        let harness = Harness.launch()
        let you = harness.phone("You"), alex = harness.phone("Alex")

        you.quickFlipCoin.tap()

        // Sent before the coin lands, so it can't be flipped again in secret.
        XCTAssertEqual(harness.sentCount.label, "1 sent")
        XCTAssertTrue(harness.waitForLabel(of: you.quickFlipResult, matching: "It's (Heads|Tails)!"))
        XCTAssertEqual(harness.lastCaption.label, you.quickFlipResult.label)
        XCTAssertTrue(alex.lastBubble.label.hasPrefix(you.quickFlipResult.label))
    }

    @MainActor
    func testFailedQuickFlipResendsTheSameResult() throws {
        let harness = Harness.launch()
        let you = harness.phone("You")
        harness.app.switches["HarnessFailNextSend"].switches.firstMatch.tap()

        you.quickFlipCoin.tap()
        let retry = you.root.buttons["QuickFlipRetry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 3))
        XCTAssertEqual(harness.sentCount.label, "0 sent")

        retry.tap()
        XCTAssertTrue(harness.waitForLabel(of: you.quickFlipResult, matching: "It's (Heads|Tails)!"))
        XCTAssertEqual(harness.sentCount.label, "1 sent")
        XCTAssertEqual(harness.lastCaption.label, you.quickFlipResult.label)
    }

    @MainActor
    func testBestOfThreePlaysToAWinnerAndRematches() throws {
        let harness = Harness.launch()
        let you = harness.phone("You")
        you.compose(title: "What should we eat for dinner?", heads: "Burgers", tails: "Shawarma")

        XCTAssertEqual(harness.lastCaption.label, "What should we eat for dinner?")
        XCTAssertEqual(harness.app.staticTexts["HarnessLastSubcaption"].label, "Burgers 0 – 0 Shawarma")

        you.openLastBubble()
        XCTAssertEqual(you.root.staticTexts["MatchTitle"].label, "What should we eat for dinner?")
        let rematch = you.root.buttons["MatchRematchButton"]
        for _ in 0..<3 where !rematch.exists {
            you.flip()
            // The score, and Rematch, show once the coin lands.
            XCTAssertTrue(harness.waitForLabel(of: you.status, matching: "(?!Flipping).*"))
        }
        XCTAssertTrue(rematch.waitForExistence(timeout: 3))
        XCTAssertTrue(harness.waitForLabel(of: you.status, matching: "(Burgers|Shawarma) wins 2–[01]"))
        XCTAssertTrue(you.root.staticTexts["MatchRound2"].exists)

        rematch.tap()
        XCTAssertTrue(harness.waitForLabel(of: you.status, matching: "Best of 3 · first to 2"))
        XCTAssertEqual(you.root.staticTexts["MatchHeadsScore"].label, "0")
        XCTAssertEqual(you.root.staticTexts["MatchTailsScore"].label, "0")
        XCTAssertFalse(you.root.staticTexts["MatchRound1"].exists)
    }

    /// What the other person sees: the bubble updating in the chat, and the
    /// open match updating as soon as someone else flips.
    @MainActor
    func testTheOtherPersonSeesEachFlip() throws {
        let harness = Harness.launch()
        let you = harness.phone("You"), alex = harness.phone("Alex")
        you.compose(title: "Who drives?")

        XCTAssertTrue(harness.waitForLabel(of: alex.lastBubble, matching: "Who drives\\?\\. Heads 0 – 0 Tails.*"))

        you.openLastBubble()
        you.flip()
        XCTAssertTrue(harness.waitForLabel(of: alex.lastBubble, matching: "Who drives\\?\\. (Heads 1 – 0|Heads 0 – 1) Tails.*"))
        XCTAssertEqual(alex.root.buttons.matching(identifier: "ChatBubble").count, 1, "One bubble per match")

        alex.openLastBubble()
        XCTAssertTrue(alex.root.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertFalse(alex.root.staticTexts["MatchRound1"].label.contains("You"))

        you.flip()
        XCTAssertTrue(alex.root.staticTexts["MatchRound2"].waitForExistence(timeout: 3))
        XCTAssertTrue(harness.waitForLabel(of: alex.status, matching: "(Round 2: .*|(Heads|Tails) wins 2–0)"))
    }

    /// With turns, the starter goes last: Alex (next in the chat) flips first.
    @MainActor
    func testTakeTurnsOnlyLetsThePersonWhoseTurnItIsFlip() throws {
        let harness = Harness.launch()
        let you = harness.phone("You"), alex = harness.phone("Alex")
        you.compose(title: "Who drives?", whoFlips: "Take Turns")

        you.openLastBubble()
        XCTAssertFalse(you.flipButton.isEnabled)
        XCTAssertEqual(you.flipButton.label, "Not Your Turn")
        XCTAssertTrue(you.root.buttons["MatchSkipButton"].exists)

        alex.openLastBubble()
        alex.flip()
        XCTAssertTrue(alex.root.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertTrue(alex.root.staticTexts["MatchRound1"].label.contains("You"))
        XCTAssertTrue(harness.waitForLabel(of: alex.flipButton, matching: "Not Your Turn"))

        // Your open match shows Alex's flip, and now it's your turn.
        XCTAssertTrue(you.root.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertTrue(harness.waitForLabel(of: you.flipButton, matching: "Flip"))
    }

    @MainActor
    func testCallItNeedsACallBeforeFlipping() throws {
        let harness = Harness.launch()
        let you = harness.phone("You")
        you.compose(title: "Heads or tails?", callsIt: true)

        you.openLastBubble()
        XCTAssertFalse(you.flipButton.isEnabled)
        XCTAssertEqual(you.flipButton.label, "Call a Side First")

        you.root.buttons["Heads"].tap()
        you.flip()
        XCTAssertTrue(you.root.staticTexts["MatchRound1"].waitForExistence(timeout: 3))
        XCTAssertEqual(harness.sentCount.label, "2 sent")
    }
}

/// The harness, found by accessibility identifier.
@MainActor
struct Harness {
    let app: XCUIApplication

    static func launch() -> Harness {
        let app = XCUIApplication()
        app.launchArguments = ["-MatchHarness"]
        app.launch()
        return Harness(app: app)
    }

    func phone(_ name: String) -> HarnessPhone {
        HarnessPhone(app: app, root: app.otherElements["Phone-\(name)"])
    }

    var sentCount: XCUIElement { app.staticTexts["HarnessSentCount"] }
    var lastCaption: XCUIElement { app.staticTexts["HarnessLastCaption"] }

    func waitForLabel(of element: XCUIElement, matching pattern: String, timeout: TimeInterval = 3) -> Bool {
        let predicate = NSPredicate(format: "label MATCHES %@", pattern)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

/// One person's phone in the harness, and the match screens on it.
@MainActor
struct HarnessPhone {
    let app: XCUIApplication
    let root: XCUIElement

    var quickFlipCoin: XCUIElement { root.buttons["QuickFlipCoin"] }
    var quickFlipResult: XCUIElement { root.staticTexts["QuickFlipResult"] }
    var flipButton: XCUIElement { root.buttons["MatchFlipButton"] }
    var status: XCUIElement { root.staticTexts["MatchStatus"] }

    /// The newest bubble in this phone's chat.
    var lastBubble: XCUIElement {
        let bubbles = root.buttons.matching(identifier: "ChatBubble")
        return bubbles.element(boundBy: max(0, bubbles.count - 1))
    }

    /// Opens the app drawer, if it isn't open, and fills in and sends a new
    /// match (best of 3, the composer's default).
    func compose(title: String, heads: String? = nil, tails: String? = nil,
                 whoFlips: String? = nil, callsIt: Bool = false) {
        if !root.buttons["NewMatchButton"].exists {
            root.buttons["HarnessOpenDrawer"].tap()
        }
        root.buttons["NewMatchButton"].tap()
        let titleField = root.textFields["ComposerTitle"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 3))
        titleField.tap()
        titleField.typeText(title)
        for (id, name) in [("ComposerHeads", heads), ("ComposerTails", tails)] {
            guard let name else { continue }
            root.textFields[id].tap()
            root.textFields[id].typeText(name)
        }
        if let whoFlips { scrollTo(root.buttons[whoFlips]).tap() }
        if callsIt { scrollTo(root.switches["ComposerCallsIt"]).switches.firstMatch.tap() }
        root.buttons["ComposerSend"].tap()
        XCTAssertTrue(lastBubble.waitForExistence(timeout: 3))
    }

    /// Scrolls the composer until `element` is on screen: on iPhone each
    /// phone is half the screen, and the form only makes rows that show.
    @discardableResult
    func scrollTo(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<4 where !(element.exists && element.isHittable) {
            root.collectionViews.firstMatch.swipeUp(velocity: .slow)
        }
        return element
    }

    func openLastBubble() {
        lastBubble.tap()
        XCTAssertTrue(flipButton.waitForExistence(timeout: 3) || root.buttons["MatchRematchButton"].exists)
    }

    /// Taps Flip once it's enabled: it's disabled while the coin is in the air.
    func flip() {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: flipButton)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 3), .completed)
        flipButton.tap()
    }
}
#endif
