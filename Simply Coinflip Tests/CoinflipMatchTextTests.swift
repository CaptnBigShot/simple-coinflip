import Foundation
import Testing
// Shared by the iOS and watchOS unit test targets.
#if os(watchOS)
@testable import Simply_Coinflip_Watch_App
#else
@testable import Simply_Coinflip
#endif

private let ann = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

struct CoinflipMatchTextTests {
    private func burgersVsShawarma(bestOf: Int = 3, title: String = "") -> CoinflipMatch {
        CoinflipMatch(title: title, headsName: "Burgers", tailsName: "Shawarma", bestOf: bestOf, participants: [])
    }

    // MARK: Pieces

    @Test func resultTextUsesTheSideName() {
        let plain = CoinflipMatch(participants: [])
        #expect(plain.resultText(.heads) == "It's Heads!")
        #expect(plain.resultText(.tails) == "It's Tails!")
        #expect(burgersVsShawarma().resultText(.heads) == "It's Burgers!")
    }

    @Test func scoreTextUsesAnEnDashWithSpaces() {
        var match = burgersVsShawarma()
        match.flip(as: nil, result: .heads)
        match.flip(as: nil, result: .tails)
        match.flip(as: nil, result: .heads)
        #expect(match.scoreText == "Burgers 2 \u{2013} 1 Shawarma")
    }

    // MARK: Status

    @Test func statusBeforeAnyRoundIsTapToFlip() {
        #expect(burgersVsShawarma().statusText == "Tap to flip")
    }

    @Test func statusMidMatchNamesTheRoundAndItsResult() {
        var match = burgersVsShawarma()
        match.flip(as: nil, result: .heads)
        match.flip(as: nil, result: .tails)
        #expect(match.statusText == "Round 2: Shawarma")
    }

    @Test func statusForAWonMatchUsesAnEnDashWithoutSpaces() {
        var match = burgersVsShawarma()
        match.flip(as: nil, result: .heads)
        match.flip(as: nil, result: .tails)
        match.flip(as: nil, result: .heads)
        #expect(match.statusText == "Burgers wins 2\u{2013}1")
    }

    @Test func statusForAFlippedBestOfOneIsTheResult() {
        var match = burgersVsShawarma(bestOf: 1)
        match.flip(as: nil, result: .heads)
        #expect(match.statusText == "It's Burgers!")
    }

    // MARK: Message bubble

    @Test func untitledQuickFlipBubble() {
        let match = CoinflipMatch.quickFlip(by: ann, result: .heads)
        #expect(match.caption == "It's Heads!")
        #expect(match.subcaption == nil)
        #expect(match.bestOfText == nil)
        #expect(match.summaryText == "It's Heads!")
        #expect(match.accessibilityText == "It's Heads!")
    }

    @Test func titledBestOfOneBubbleBeforeItsFlip() {
        let match = CoinflipMatch(title: "Dinner?", headsName: "Burgers", tailsName: "Shawarma", participants: [])
        #expect(match.caption == "Dinner?")
        #expect(match.subcaption == "Burgers or Shawarma")
        #expect(match.bestOfText == nil)
        #expect(match.summaryText == "Dinner?")
        #expect(match.accessibilityText == "Dinner?. Burgers or Shawarma")
    }

    @Test func titledBestOfOneBubbleAfterItsFlip() {
        var match = CoinflipMatch(title: "Dinner?", headsName: "Burgers", tailsName: "Shawarma", participants: [])
        match.flip(as: nil, result: .tails)
        #expect(match.caption == "Dinner?")
        #expect(match.subcaption == "It's Shawarma!")
        #expect(match.bestOfText == nil)
        #expect(match.summaryText == "It's Shawarma!")
        #expect(match.accessibilityText == "Dinner?. It's Shawarma!")
    }

    @Test func titledBestOfThreeBubbleWithRounds() {
        var match = burgersVsShawarma(title: "Dinner?")
        match.flip(as: nil, result: .heads)
        match.flip(as: nil, result: .tails)
        #expect(match.caption == "Dinner?")
        #expect(match.subcaption == "Burgers 1 \u{2013} 1 Shawarma")
        #expect(match.bestOfText == "Best of 3")
        #expect(match.summaryText == "Round 2: Shawarma")
        #expect(match.accessibilityText == "Dinner?. Burgers 1 \u{2013} 1 Shawarma. Best of 3")
    }

    @Test func titledBestOfThreeBubbleBeforeAnyRound() {
        let match = burgersVsShawarma(title: "Dinner?")
        #expect(match.subcaption == "Burgers 0 \u{2013} 0 Shawarma")
        #expect(match.summaryText == "Dinner?")
    }

    @Test func untitledBestOfThreeBubbleUsesTheStatusAsCaption() {
        var match = burgersVsShawarma()
        match.flip(as: nil, result: .heads)
        #expect(match.caption == "Round 1: Burgers")
        #expect(match.subcaption == "Burgers 1 \u{2013} 0 Shawarma")
    }
}
