import Foundation

/// The words shown for a match, in the app and in its message bubble.
///
/// The extension can't learn anyone's name, so none of these name people.
extension CoinflipMatch {
    /// "It's Heads!", or "It's Burgers!" with a renamed side.
    func resultText(_ side: CoinflipResult) -> String {
        "It's \(name(of: side))!"
    }

    /// "Burgers 2 – 1 Shawarma".
    var scoreText: String {
        "\(headsName) \(wins(.heads)) – \(wins(.tails)) \(tailsName)"
    }

    /// "Best of 3", or `nil` for a single flip.
    var bestOfText: String? {
        bestOf > 1 ? "Best of \(bestOf)" : nil
    }

    /// Where the match stands, in one line: "Tap to flip", "Round 2: Burgers",
    /// "Burgers wins 2–1", or "It's Burgers!" for a single flip.
    var statusText: String {
        if let winner {
            return bestOf == 1
                ? resultText(winner)
                : "\(name(of: winner)) wins \(wins(winner))–\(wins(winner.opposite))"
        }
        if let last = rounds.last {
            return "Round \(rounds.count): \(name(of: last.result))"
        }
        return "Tap to flip"
    }

    // MARK: Message bubble

    /// The bubble's main line: the question, or the status if there isn't one.
    var caption: String {
        title.isEmpty ? statusText : title
    }

    /// The bubble's second line: the score, or for a single flip with a
    /// question, the two sides until it's flipped and then the result.
    var subcaption: String? {
        if bestOf > 1 { return scoreText }
        guard !title.isEmpty else { return nil }
        return winner.map(resultText) ?? "\(headsName) or \(tailsName)"
    }

    /// What Messages shows in place of an earlier bubble of the same match.
    var summaryText: String {
        rounds.isEmpty && !title.isEmpty ? title : statusText
    }

    /// The bubble read as one sentence.
    var accessibilityText: String {
        [caption, subcaption, bestOfText].compactMap { $0 }.joined(separator: ". ")
    }
}
