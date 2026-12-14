# Simply Coinflip

## Tap, Flip, Track
Your ultimate pocket decision maker! Tap to flip, swipe to reset, and let the coin decide your fate.

Get ready to flip your luck! Enjoy the ultimate coin-flipping experience on your iPhone, iPad and Apple Watch. Tap to flip, swipe to reset, and track your luck with session statistics. Simple, sleek, and endlessly entertaining!

Support & Privacy Policy:
https://captnbigshot.github.io/simple-coinflip/

## Development

Open `Simply Coinflip.xcodeproj` in Xcode. There are two schemes: **Simply Coinflip** (iPhone and iPad, iOS 17.4+) and **Simply Coinflip Watch App** (watchOS 10.4+). Both apps are built from the same source files in `Simply Coinflip/`.

Run the tests with ⌘U in Xcode, or from the command line:

```sh
xcodebuild test -project "Simply Coinflip.xcodeproj" -scheme "Simply Coinflip" \
  -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO
```

GitHub Actions runs both schemes' tests on every push to `main` and on pull requests.
