import XCTest

// Shared by the iOS and watchOS UI test targets, but Messages extensions are
// iOS-only.
#if os(iOS)
/// Drives the Messages extension inside the Simulator's Messages app at a
/// watchable pace, so `scripts/demo.py record messages` can capture it.
/// Skipped unless DEMO_RECORDING=1. Like `DemoRecordingTests`, each step
/// prints a DEMO_EVENT line that the script uses for captions.
///
/// The script installs the app first: this test only launches Messages, so
/// xcodebuild wouldn't install it.
final class MessagesDemoTests: XCTestCase {
    @MainActor
    func testMessagesDemo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DEMO_RECORDING"] == "1",
                          "Only runs when recording the demo")

        func mark(_ label: String) { print("DEMO_EVENT|\(label)|\(Date().timeIntervalSince1970)") }
        func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

        let messages = Messages()
        messages.openFirstConversation()
        pause(1)

        mark("start")
        pause(1)
        mark("Open Simply Coinflip from the + menu")
        messages.openExtension()
        pause(2)

        mark("Tap the coin for a quick flip")
        messages.app.buttons["QuickFlipCoin"].tap()
        pause(2)
        messages.send()
        pause(2)

        mark("Or start a match")
        messages.app.buttons["NewMatchButton"].tap()
        messages.type("What should we eat for dinner?", into: "ComposerTitle")
        messages.type("Burgers", into: "ComposerHeads")
        messages.type("Shawarma", into: "ComposerTails")
        pause(1.5)
        messages.app.buttons["ComposerSend"].tap()
        pause(1)
        messages.send()
        pause(2)

        mark("Tap the bubble to play")
        messages.openLastMatchBubble()
        pause(1.5)
        for round in 1...3 {
            if round == 2 { mark("Flip again until someone wins") }
            messages.app.buttons["MatchFlipButton"].tap()
            pause(2.5)
            if messages.app.buttons["MatchRematchButton"].exists { break }
        }
        pause(1)
        // In the Simulator each flip waits in the input field; on a phone it
        // has already been sent.
        mark("The bubble keeps the score")
        messages.collapse()
        messages.send()
        pause(3)
        mark("end")
    }
}

extension MessagesDemoTests {
    /// Two people in the debug harness, side by side on an iPad, so
    /// `scripts/demo.py record pair` can show what each sees of the other's
    /// flips: in the chat, and with the match open. Real Messages can only
    /// show one conversation at a time.
    @MainActor
    func testTwoPeopleDemo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DEMO_RECORDING"] == "1",
                          "Only runs when recording the demo")

        func mark(_ label: String) { print("DEMO_EVENT|\(label)|\(Date().timeIntervalSince1970)") }
        func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

        let harness = Harness.launch()
        let you = harness.phone("You"), alex = harness.phone("Alex")
        pause(1)

        mark("start")
        pause(1)
        mark("You start a match, taking turns")
        you.compose(title: "What should we eat for dinner?", heads: "Burgers", tails: "Shawarma",
                    whoFlips: "Take Turns")
        pause(2)

        mark("Alex taps the bubble and flips first")
        alex.openLastBubble()
        pause(1.5)
        alex.flip()
        pause(2.5)

        mark("You see the bubble update in the chat")
        pause(2)
        you.openLastBubble()
        pause(2)

        // Turns go Alex, You, Alex: whoever's turn it is flips, and the
        // other watches it land on their open screen.
        var turns = [(you, "You flip, and Alex sees it land"), (alex, "Alex flips, and you see it land")]
        for _ in 0..<2 where !you.root.buttons["MatchRematchButton"].exists {
            let (phone, caption) = turns.removeFirst()
            mark(caption)
            phone.flip()
            pause(3.5)
        }
        pause(2)
        mark("end")
    }
}

/// The Simulator's Messages app, and the steps the demo takes in it.
/// The Simulator's Messages app, for tests that drive the extension in it.
@MainActor
struct Messages {
    let app = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")

    /// Opens the Simulator's first test conversation. A tap before the list
    /// has settled can be lost, so it taps again until the conversation opens.
    func openFirstConversation() {
        app.launch()
        let conversation = app.cells.matching(NSPredicate(format: "label CONTAINS '555-1212'")).firstMatch
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        for _ in 0..<3 where !app.buttons["add"].exists {
            conversation.tap()
            _ = app.buttons["add"].waitForExistence(timeout: 3)
        }
        XCTAssertTrue(app.buttons["add"].exists)
    }

    /// Opens the + menu and scrolls its list of apps to Simply Coinflip.
    func openExtension() {
        // On iPad the conversation opens with the keyboard up, and then the
        // + button doesn't open the menu.
        let hide = app.keyboards.buttons["Hide keyboard"]
        if hide.exists { hide.tap() }
        let list = app.cells["Audio"]
        for _ in 0..<3 where !list.exists {
            app.buttons["add"].tap()
            _ = list.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(list.exists)
        // A swipe while the menu is still animating in lands as a tap.
        Thread.sleep(forTimeInterval: 1)
        let row = app.cells.matching(NSPredicate(format: "label == 'Simply Coinflip'")).firstMatch
        for _ in 0..<5 where !row.waitForExistence(timeout: 1) {
            list.swipeUp()
        }
        // A tap while the list is still scrolling is lost, so tap until the
        // extension opens: in the drawer on iPhone, and expanded, with the
        // composer, on iPad.
        let opened = app.buttons.matching(NSPredicate(
            format: "identifier IN %@", ["QuickFlipCoin", "ComposerSend"])).firstMatch
        for _ in 0..<3 where !opened.exists {
            Thread.sleep(forTimeInterval: 0.5)
            if row.exists { row.tap() }
            _ = opened.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(opened.exists)
    }

    func type(_ text: String, into identifier: String) {
        let field = app.textInput(identifier, timeout: 5)
        XCTAssertTrue(field.exists)
        field.tap()
        field.typeText(text)
    }

    /// Taps Messages' send arrow. In the Simulator, Messages puts a message
    /// from the extension in the input field rather than sending it.
    /// It appears once the message has been staged, and a tap while the
    /// extension is still collapsing is lost, so it taps until it's gone.
    func send() {
        let button = app.buttons["sendButton"]
        guard button.waitForExistence(timeout: 5) else { return }
        for _ in 0..<3 where button.exists {
            Thread.sleep(forTimeInterval: 0.5)
            button.tap()
            _ = button.waitForNonExistence(timeout: 2)
        }
    }

    func openLastMatchBubble() {
        app.links.matching(NSPredicate(format: "label BEGINSWITH 'What should we eat'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["MatchFlipButton"].waitForExistence(timeout: 5))
    }

    /// Drags the expanded extension back down to the drawer.
    func collapse() {
        app.buttons["Sheet Grabber"].swipeDown()
        XCTAssertTrue(app.buttons["QuickFlipCoin"].waitForExistence(timeout: 5))
    }
}
#endif
