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
        // It appears once the coin lands.
        XCTAssertTrue(retry.waitForExistence(timeout: 6))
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

        you.reveal(rematch).tap()
        XCTAssertTrue(harness.waitForLabel(of: you.status, matching: "Best of 3 · first to 2"))
        XCTAssertEqual(you.root.staticTexts["MatchHeadsScore"].label, "0")
        XCTAssertEqual(you.root.staticTexts["MatchTailsScore"].label, "0")
        XCTAssertFalse(you.root.staticTexts["MatchRound1"].exists)
    }

    /// Flip All sends the finished match at once; both phones play its rounds.
    @MainActor
    func testFlipAllPlaysToAWinner() throws {
        let harness = Harness.launch()
        let you = harness.phone("You"), alex = harness.phone("Alex")
        you.compose(title: "Who drives?")
        alex.openLastBubble()
        you.openLastBubble()

        you.reveal(you.root.buttons["MatchFlipAllButton"]).tap()
        XCTAssertEqual(harness.sentCount.label, "2 sent", "The whole match goes in one message")
        XCTAssertTrue(harness.waitForLabel(of: harness.lastCaption, matching: "Who drives\\?"))
        XCTAssertTrue(harness.waitForLabel(of: harness.app.staticTexts["HarnessLastSubcaption"], matching: "Heads (2 – [01]|[01] – 2) Tails"))

        for phone in [you, alex] {
            XCTAssertTrue(phone.root.buttons["MatchRematchButton"].waitForExistence(timeout: 10))
            XCTAssertTrue(harness.waitForLabel(of: phone.status, matching: "(Heads|Tails) wins 2–[01]"))
            XCTAssertTrue(phone.root.staticTexts["MatchRound2"].exists)
        }
        XCTAssertFalse(you.root.buttons["MatchFlipAllButton"].exists)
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

        you.reveal(you.root.buttons["Heads"]).tap()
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

extension XCUIElement {
    /// The text input with this identifier. A multi-line `TextField` shows up
    /// as a text view or a text field, depending on the iOS version and the
    /// screen width, so this finds either, preferring one that can be tapped.
    func textInput(_ identifier: String, timeout: TimeInterval = 3) -> XCUIElement {
        let types = [XCUIElement.ElementType.textField, .textView].map { $0.rawValue }
        let query = descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ AND elementType IN %@", identifier, types))
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let input = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) {
                return input
            }
            Thread.sleep(forTimeInterval: 0.2)
        } while Date() < deadline
        return query.firstMatch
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
        // While the keyboard is up, some iOS versions (26.2) report the form's
        // rows in the wrong places, so set the options first and type last.
        let options = whoFlips != nil || callsIt
        if let whoFlips { tapInForm(root.buttons[whoFlips]) }
        if callsIt {
            reveal(root.switches["ComposerCallsIt"])
            tapInForm(root.switches["ComposerCallsIt"].switches.firstMatch)
        }
        // Return in Heads goes on to Tails, so typing Tails needs no tap: on a
        // small iPhone the phone is too short to scroll to it reliably.
        let fields = [("ComposerTitle", title), ("ComposerHeads", heads.map { tails == nil ? $0 : $0 + "\n" }),
                      ("ComposerTails", tails)]
        for (id, text) in fields {
            guard let text else { continue }
            if id == "ComposerTails", heads != nil {
                root.typeText(text)
                continue
            }
            let field = root.textInput(id)
            // Back up the form to the question, if the options scrolled it down.
            reveal(field, startingAbove: options)
            XCTAssertTrue(field.exists, "No \(id) field")
            // A tap just after a scroll can be lost, and on some iOS versions a
            // multi-line field on screen reports that it can't be tapped, so
            // tap where it is until it has the keyboard.
            let focused = NSPredicate(format: "hasKeyboardFocus == true")
            for _ in 0..<3 where !focused.evaluate(with: field) {
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: focused, object: field)], timeout: 2)
            }
            root.typeText(text)
        }
        root.buttons["ComposerSend"].tap()
        XCTAssertTrue(lastBubble.waitForExistence(timeout: 3))
    }

    /// Scrolls this phone's screen until `element` is inside the phone, so a
    /// tap lands on it: on a small iPhone each phone is a short half of the
    /// screen, and the composer and the match are taller than that.
    @discardableResult
    func reveal(_ element: XCUIElement, startingAbove: Bool = false) -> XCUIElement {
        // Short drags, without momentum, so a row isn't scrolled past. The
        // form creates its rows only as they scroll into view, so a row that
        // doesn't exist is further down, unless it was last seen above.
        // The form runs under its navigation bar, where a tap lands on the bar.
        var visible = root.frame
        let form = root.collectionViews.firstMatch
        if form.exists { visible = visible.intersection(form.frame) }
        let bar = root.navigationBars.firstMatch
        if bar.exists, bar.frame.maxY > visible.minY {
            visible = CGRect(x: visible.minX, y: bar.frame.maxY,
                             width: visible.width, height: max(0, visible.maxY - bar.frame.maxY))
        }
        var above = startingAbove
        for _ in 0..<10 {
            if element.exists {
                let frame = element.frame
                if visible.contains(frame) { break }
                above = frame.midY < visible.midY
            }
            let from = root.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.35 : 0.65))
            let to = root.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.65 : 0.35))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        return element
    }

    /// Scrolls to `element` and taps it, where it is if it reports that it
    /// can't be tapped, as on some iOS versions it does while on screen.
    func tapInForm(_ element: XCUIElement) {
        reveal(element)
        XCTAssertTrue(element.exists, "Can't find \(element)")
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    func openLastBubble() {
        lastBubble.tap()
        XCTAssertTrue(flipButton.waitForExistence(timeout: 3) || root.buttons["MatchRematchButton"].exists)
    }

    /// Taps Flip once it's enabled: it's disabled while the coin is in the air.
    func flip() {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: flipButton)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 3), .completed)
        reveal(flipButton).tap()
    }
}
#endif
