import SwiftUI

@main
struct SimplyCoinflipApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG && os(iOS)
            if ProcessInfo.processInfo.arguments.contains("-MatchHarness") {
                MatchHarness()
            } else {
                CoinflipHome()
            }
            #else
            CoinflipHome()
            #endif
        }
    }
}
