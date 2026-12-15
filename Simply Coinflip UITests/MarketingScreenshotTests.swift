import XCTest

// Shared by the iOS and watchOS UI test targets, but Messages extensions are
// iOS-only.
#if os(iOS)
/// Plays a match in the Simulator's Messages app and takes the screenshots
/// that `scripts/screenshots.py` frames for the App Store's iMessage listing.
/// Skipped unless MARKETING_SCREENSHOTS=1. Each screenshot is attached under
/// the name the page specs in `scripts/screenshots/` use.
///
/// The script sets up the Simulator first (dark mode, 9:41) and installs the
/// app: this test only launches Messages.
final class MarketingScreenshotTests: XCTestCase {
    @MainActor
    func testMessagesScreenshots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MARKETING_SCREENSHOTS"] == "1",
                          "Only runs when taking the App Store screenshots")

        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let messages = Messages()
        messages.openFirstConversation()
        messages.openExtension()

        // The question and sides, ready to send.
        // On iPad, Messages opens the extension expanded, at the composer.
        let newMatch = messages.app.buttons["NewMatchButton"]
        if newMatch.exists { newMatch.tap() }
        messages.type("What should we eat tonight?", into: "ComposerTitle")
        messages.type("Burgers", into: "ComposerHeads")
        // Return puts the keyboard away.
        messages.type("Sushi\n", into: "ComposerTails")
        let stepper = messages.app.steppers["ComposerBestOf"]
        XCTAssertTrue(stepper.waitForExistence(timeout: 3))
        stepper.buttons.element(boundBy: stepper.buttons.count - 1).tap()  // the + button: best of 5
        XCTAssertTrue(messages.app.staticTexts["Best of 5"].waitForExistence(timeout: 3))
        snap("composer")
        messages.app.buttons["ComposerSend"].tap()
        messages.send()

        // A match part way through, then won.
        messages.openLastMatchBubble()
        flip(messages)
        flip(messages)
        snap("match")
        while !messages.app.buttons["MatchRematchButton"].exists {
            flip(messages)
        }
        snap("winner")

        // The chat with the match's bubble, and the drawer on iPhone. iPad has
        // no drawer, and no quick flip without one.
        if isPad {
            messages.send()
            Thread.sleep(forTimeInterval: 1.5)
            snap("chat")
            return
        }
        messages.collapse()
        messages.send()
        Thread.sleep(forTimeInterval: 1.5)
        snap("chat")

        // A quick flip in the drawer.
        messages.app.buttons["QuickFlipCoin"].tap()
        _ = messages.app.staticTexts["QuickFlipResult"].waitForExistence(timeout: 5)
        Thread.sleep(forTimeInterval: 1.5)
        snap("quick")
    }

    /// Flips and waits for the coin to land, so the screenshot shows the result.
    @MainActor
    private func flip(_ messages: Messages) {
        let button = messages.app.buttons["MatchFlipButton"]
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: button)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 5), .completed)
        button.tap()
        let status = messages.app.staticTexts["MatchStatus"]
        let landed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (label BEGINSWITH 'Flipping')"), object: status)
        _ = XCTWaiter().wait(for: [landed], timeout: 5)
        Thread.sleep(forTimeInterval: 1)
    }

    /// Attaches a screenshot of the whole screen under `name`.
    @MainActor
    private func snap(_ name: String) {
        Thread.sleep(forTimeInterval: 0.5)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SCREENSHOT|\(name)")
    }
}
#endif
