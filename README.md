# Simply Coinflip

## Tap, Flip, Track
Your ultimate pocket decision maker! Tap to flip, swipe to reset, and let the coin decide your fate.

Get ready to flip your luck! Enjoy the ultimate coin-flipping experience on your iPhone, iPad and Apple Watch. Tap to flip, swipe to reset, and track your luck with session statistics. Simple, sleek, and endlessly entertaining!

| iPhone | Apple Watch |
| --- | --- |
| <img src="docs/demo-ios.gif" width="280" alt="Flipping a coin on iPhone"> | <img src="docs/demo-watchos.gif" width="280" alt="Flipping a coin on Apple Watch"> |

### In Messages
Flip together in any iMessage chat. Send a quick flip from the app drawer, or start a match: ask a question ("What should we eat for dinner?"), name each side (Burgers or Shawarma), and play best of 1, 3, 5 or more. Choose who flips (anyone, taking turns, or only you) and whether to call it first. Each flip updates the match's bubble, and the result is sent the moment the coin is tapped, so nobody can quietly flip again. People without the app see the bubble's picture and score, and can install the app from it.

| In a chat | Two people, side by side |
| --- | --- |
| <img src="docs/demo-messages.gif" width="280" alt="A quick flip and a best-of-3 match in Messages"> | <img src="docs/demo-pair.gif" width="420" alt="Two people taking turns in a match, each seeing the other's flips"> |

Support & Privacy Policy:
https://captnbigshot.github.io/simple-coinflip/

## Development

Open `Simply Coinflip.xcodeproj` in Xcode. There are two schemes: **Simply Coinflip** (iPhone and iPad, iOS 17.4+) and **Simply Coinflip Watch App** (watchOS 10.4+). Both apps are built from the same source files in `Simply Coinflip/`. The iPhone app embeds the Messages extension, **Simply Coinflip Messages**, whose own code is in `Simply Coinflip Messages/`.

To try the extension in the Simulator, run the **Simply Coinflip Messages** scheme (Xcode creates it the first time) and choose Messages as the app to run: the simulator's Messages app has a test conversation with two sides. The Simulator's two test conversations are the two ends of one chat, so you can play both sides: send from one, then open the other. In a Debug build, launching the iPhone app with the argument `-MatchHarness` shows a stand-in for Messages with two people's phones side by side, which is what the UI tests use.

Run the tests with ⌘U in Xcode, or from the command line:

```sh
xcodebuild test -project "Simply Coinflip.xcodeproj" -scheme "Simply Coinflip" \
  -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO
```

GitHub Actions runs both schemes' tests on pull requests and before every upload.

The demo GIFs above come from `scripts/demo.py record ios|watchos|messages <dir>`, which records a headless simulator while UI tests drive the app (needs `ffmpeg`). `messages` plays a match in the Simulator's Messages app, and `pair` plays one between two people in the harness, on an iPad.

## Releasing

Releases are automated with [fastlane](https://fastlane.tools) and GitHub Actions (`.github/workflows/deploy.yml`):

- **Every push to `main`** is tested, then built and uploaded to TestFlight. The version comes from `MARKETING_VERSION` in the project, and the build number is the commit count.
- **A `vX.Y.Z` tag on `main`** submits that commit's TestFlight build for App Review, along with the App Store listing in `fastlane/metadata` and `fastlane/screenshots`. It's released as soon as Apple approves it.

To release:

1. Write the release notes in `fastlane/metadata/en-US/release_notes.txt`, and make any other listing changes, on `main`.
   The iMessage screenshots in `fastlane/screenshots/iMessage` come from `scripts/screenshots.py all`, which plays a match in the Simulator's Messages app on an iPhone and an iPad and frames the shots like the rest of the listing. Headlines and pages are in `scripts/screenshots/imessage.json`; `scripts/screenshots.py compose` redraws them without taking the shots again.
2. Tag the commit on `main` whose TestFlight build you want to ship, with the version in the project: `git tag v1.2 && git push origin v1.2`.
3. Then bump `MARKETING_VERSION` for the next version. TestFlight doesn't accept new builds for a version that has been released.

The signing certificate and App Store Connect API key are secrets of the `app-store` GitHub environment, which only `main` and `v*` tags can use. To set them up again (for example, when the certificate expires after a year), create an App Store Connect API key with the Admin role, then run:

```sh
ASC_KEY_ID=… ASC_ISSUER_ID=… ASC_KEY_PATH=~/Downloads/AuthKey_….p8 bundle exec fastlane setup_signing
```

`bundle exec fastlane download_listing` (same variables) copies the live listing from App Store Connect into `fastlane/`, if it was changed there.
