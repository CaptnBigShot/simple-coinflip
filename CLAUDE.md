# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Simply Coinflip is a SwiftUI coin-flip app for iPhone/iPad (iOS 17.4+) with a companion Apple Watch app (watchOS 10.4+) and a Messages extension for flipping together in iMessage chats. It has no third-party dependencies and uses Swift 6 language mode. The GitHub repo is named `simple-coinflip`; keep that name, even though the app is "Simply Coinflip". The support and privacy page is served by GitHub Pages from the `support-page` branch, which is a separate branch from the app code.

## Build & test

If `xcode-select` points at CommandLineTools, prefix `xcodebuild` with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. Always pass `-parallel-testing-enabled NO`, because the watch UI test runner fails to launch on the simulator clones that parallel testing creates.

`xcodebuild test` opens the Simulator app, which takes focus from whatever the user is doing. To run headless, set `defaults write com.apple.dt.xcodebuild IDELaunchSimulatorApplicationForTestSessions -bool NO` before the run, then `defaults delete` it afterwards. Check first that it isn't already set, and if it is, leave it alone. `scripts/demo.py` already does this.

```sh
# iOS: unit + UI tests (scheme uses Simply Coinflip.xctestplan)
xcodebuild test -project "Simply Coinflip.xcodeproj" -scheme "Simply Coinflip" \
  -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO

# watchOS
xcodebuild test -project "Simply Coinflip.xcodeproj" -scheme "Simply Coinflip Watch App" \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' -parallel-testing-enabled NO

# One XCTest UI test / one Swift Testing suite
xcodebuild test ... -only-testing:"Simply Coinflip UITests/CoinflipUITests/testTapShowsResult"
xcodebuild test ... -only-testing:"Simply Coinflip Tests/CoinRevealTests"
```

CI (`.github/workflows/tests.yml`) runs both schemes. It skips changes that only touch docs or scripts, cancels a PR's older runs when a newer push arrives, and stores nothing on success; on failure it keeps the test results as an artifact for 7 days. Keep it that way: no caches or artifacts on successful runs. No linter is configured.

## Releasing

`.github/workflows/deploy.yml` runs fastlane (`fastlane/Fastfile`; `bundle install` first, Ruby from `.ruby-version`). Every push to `main` runs the tests through `tests.yml` and then `fastlane beta`, which uploads to TestFlight. A `vX.Y.Z` tag runs `fastlane release`, which submits that commit's TestFlight build with the listing in `fastlane/metadata` and `fastlane/screenshots`, and releases it on approval. The tag must equal `v` + `MARKETING_VERSION` and be on `main`. The build number is `git rev-list --count HEAD`, which is how a tag finds the build that `main` already uploaded; don't set `CURRENT_PROJECT_VERSION` by hand.

- CI signs manually with an Apple Distribution certificate from the `app-store` environment's secrets. Xcode's automatic signing would need a new development certificate on every fresh runner. `fastlane setup_signing` creates the certificate and stores the secrets.
- The screenshots in `fastlane/screenshots` are the designed marketing images from App Store Connect. Don't replace them with plain simulator captures. The API can't download the original files, only re-rendered copies, so a release uploads only the screenshot sets (a device in a language, such as iMessage on 6.5" iPhones) with a file added or changed since the previous release tag, and replaces just those sets in App Store Connect. Every other set keeps what App Store Connect carried over from the last version. A set whose files were only deleted isn't noticed: delete it in App Store Connect too.
- `fastlane/metadata/review_information` and `trade_representative_contact_information` hold personal contact details and are gitignored: this is a public repo. Without them, a release leaves those fields unchanged in App Store Connect.
- A release also sets the age rating from `fastlane/age_rating.json`, and App Review's contact details from the `REVIEW_FIRST_NAME`, `REVIEW_LAST_NAME`, `REVIEW_EMAIL` and `REVIEW_PHONE` secrets (the phone number starts with `+` and the country code). App Store Connect won't take a submission without them. The App Review notes come from `fastlane/review_notes.txt`, which tells reviewers where to find the iMessage app.
- `ITSAppUsesNonExemptEncryption = NO` is set on both apps so that uploads don't stop at the export-compliance question.
- Every shipping target is listed in `TARGETS` in the Fastfile, with its bundle ID. CI registers a missing App ID before it fetches the profiles, so a new extension needs only that entry.
- An app with a Messages extension needs iMessage screenshots in the listing, in `fastlane/screenshots/iMessage`. `scripts/screenshots.py` makes them: `capture iphone|ipad` plays a match in the Simulator's Messages app (`MarketingScreenshotTests`, skipped unless `MARKETING_SCREENSHOTS=1`) on a simulator of its own that it erases each time, and `compose` frames the shots on the gradient with a headline, as `scripts/screenshots/imessage.json` lists them (`Compose.swift`, SwiftUI's `ImageRenderer`). Change a headline or a page there and rerun `compose`; rerun `capture` when the screens change. Look at the `build/screenshots/preview-*.png` it writes before committing. The pages for the main listing are still the designed originals.

## Architecture

**One set of sources, two apps.** Every Swift file in `Simply Coinflip/` belongs to both the iOS target and the watch target through target membership in `project.pbxproj`, except `Views/Match/`, which uses iOS-only controls and belongs to the iOS app and the Messages extension. `Simply Coinflip Watch App/` contains only preview assets. The tests are shared the same way: each file in `Simply Coinflip Tests/` and `Simply Coinflip UITests/` is in both the iOS and the watch test target. Unit tests choose which module to import with `#if os(watchOS)`. When you add a source or test file, add it to both matching targets. Shared code must compile on watchOS, so avoid UIKit.

**State.** `CoinflipHome` owns all of it in `@State`:
- `CoinflipSession`: the last result and the heads/tails tally.
- `CoinReveal`: whether the result is showing or the coin is in the air.

Both are plain structs, and child views get plain values. Don't make them `@Observable` or pass them down as objects. Each time that was tried, the animations changed: the fading-out text picked up the new result, and on watchOS the reset stopped fading.

**Flip behaviour.** This is deliberate product behaviour; keep it:
- A tap starts the flip animation, then records the result. This order matters: `withAnimation` first commits any pending state changes, so recording first would draw the new result before the coin goes up.
- If the result is showing, the coin animates for 1s before the new result appears.
- If the coin is already in the air, the new result appears at once, so rapid taps are never held up.
- Every flip carries an ID. `CoinReveal.land(_:)` ignores IDs that a later tap or reset has superseded, so a stale timer can't hide a newer result. `CoinRevealTests` covers this.

**Messages extension.** The `Simply Coinflip Messages` target is embedded in the iOS app. Its folder holds only what needs the Messages framework: `MessagesViewController` and `MatchMessage`. Everything else it shares with the app:
- `Models/CoinflipMatch*.swift` (iOS, watch and extension): a best-of-N match with a question, side names, who flips and calls. `CoinflipMatch+Link` writes the whole match into the message URL's fragment, so the message carries it and nothing is stored or hosted. It reads URLs from other devices, so it validates them strictly; `CoinflipMatchLinkTests` covers this.
- `Views/Match/` (iOS app and extension): the screens. `MessagesViewController` works out a `MessagesScreen` value and passes it to `MessagesRoot`, with `MatchActions` closures for sending. The same rule as above applies: plain values, no `@Observable`.
- Every flip is sent with `MSConversation.send(_:)` in the same tap that flips, so nobody can re-flip before others see it. A failed send offers to resend the same match, never a new flip. Each flip of a match goes in the match's `MSSession`, so the chat shows one bubble per match.
- Flip All flips the rest of a match in one tap and sends the finished match as one message; each phone then plays its rounds one at a time. It's offered only where nobody takes turns or calls a side (it would take others' turns or skip their calls), and not when the next flip decides the match anyway (`CoinflipMatch.canFlipAll`).
- The extension can't learn anyone's name, so the screens and captions never name people except "You".
- In the drawer, only one quick flip is in the air at a time, unlike the app's rapid taps, because each flip is a message.
- The UI tests don't drive Messages: in the Simulator it stages each message in the input field instead of sending it, it's slow, and it shows one conversation at a time. In Debug, the app launched with `-MatchHarness` shows `MatchHarness`, a stand-in for Messages with two phones, You and Alex, side by side (one above the other on iPhone). They share one chat, and a flip reaches the other phone's open match the way `didReceive` does. `MatchUITests` drive it, each step on a named phone. `MessagesDemoTests` records `docs/demo-messages.gif` in the real Messages app (`scripts/demo.py record messages`) and `docs/demo-pair.gif` in the harness on an iPad (`record pair`).
- A match screen shows a flip only once its coin lands, whether this phone flipped or someone else did. Messages hands the sent match back after every send; `MatchView` ignores a match it already has. On an iPhone, Messages also selects the bubble just sent: opening the match that's already showing keeps its screen (`MessagesScreen.Content.opening`), or the coin in the air would land at once.

**Swipe.** A swipe in any direction resets the session. The `DragGesture` must stay after `.background` in `CoinflipHome`; if it comes first, watchOS doesn't recognise the swipe. The minimum swipe distance is set per device in `CoinflipLayout`.

**Layout.** `CoinflipLayout` holds the size-dependent values. On iOS it picks `.compact` or `.regular` from `horizontalSizeClass`, and on watchOS it uses `.watch`. iPhone is portrait-only; iPad keeps every orientation, because iPad multitasking requires it. Colours and SF Symbols for each result live in `CoinflipResult+Appearance.swift`: heads = `brain.head.profile`, tails = `cat`.

## Checking animations

Unit and UI tests can't see animation frames, so they can't catch a change like the result showing up too early. Check any change to `Views/Coinflip/` or to flip, reveal or reset behaviour against `main`:

```sh
git worktree add /tmp/coinflip-main main
scripts/demo.py record ios /tmp/demo/before --repo /tmp/coinflip-main
scripts/demo.py record ios /tmp/demo/after
scripts/demo.py compare /tmp/demo/before /tmp/demo/after /tmp/demo/compare
```

Repeat with `watchos`, then look at every sheet in `/tmp/demo/compare`. Each one shows frames every 0.2s for one demo step, BEFORE above AFTER. The flips are random, so the colours will differ between rows; the timing and what's visible when must not. `record` also writes a captioned `demo.gif`, which is useful for PRs. The scripted steps are in `DemoRecordingTests`, which is skipped unless `DEMO_RECORDING=1`.

## Tests

- Unit tests use Swift Testing; UI tests use XCTest.
- UI tests find elements by `accessibilityIdentifier`: `CoinflipResult`, `CoinflipResultIcon`, `TotalHeadsCount(Icon)`, `TotalTailsCount(Icon)`. The match screens' identifiers (`QuickFlipCoin`, `MatchFlipButton`, `ComposerSend`, and so on) are listed in `MatchUITests`. They also check the exact result text, "It's Heads!" / "It's Tails!". Keep both when editing views. `CoinflipResultIcon` must stay a `Text(Image(...))` so that it is exposed as a static text.
- XCUITest waits for the app to go idle between taps, so it can't reliably exercise reveal timing. Test that in `CoinRevealTests`.
