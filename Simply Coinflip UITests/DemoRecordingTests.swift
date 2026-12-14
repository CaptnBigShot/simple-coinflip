import XCTest

// Shared by the iOS and watchOS UI test targets.
/// Drives the app at a watchable pace so `scripts/demo.py record` can capture
/// it. Skipped unless DEMO_RECORDING=1, which the script sets via
/// TEST_RUNNER_DEMO_RECORDING. Each step prints a DEMO_EVENT line that the
/// script uses for captions and frame comparisons.
final class DemoRecordingTests: XCTestCase {
    @MainActor
    func testDemoRecording() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DEMO_RECORDING"] == "1",
                          "Only runs when recording the demo")

        func mark(_ label: String) { print("DEMO_EVENT|\(label)|\(Date().timeIntervalSince1970)") }
        func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["CoinflipResultIcon"].waitForExistence(timeout: 10))
        pause(1)

        mark("start")
        pause(1.5)
        mark("Tap to flip")
        app.tap()
        pause(2.5)
        mark("Tap again - tallies appear")
        app.tap()
        pause(2.5)
        mark("Tap to flip")
        app.tap()
        pause(2.5)
        mark("Quick taps - no waiting")
        for _ in 0..<4 { app.tap() }
        pause(2.5)
        mark("Swipe to reset")
        app.swipeUp()
        pause(2.5)
        mark("end")
    }
}
