import Foundation

/// A coin-flip match played in a Messages conversation: an optional question,
/// a name for each side, and best of `bestOf` flips.
///
/// The whole match travels inside each message (see `CoinflipMatch+Link`), so
/// every device rebuilds it from the bubble that was tapped. People are
/// identified by their index in `participants`, the conversation's
/// participant IDs when the match started.
struct CoinflipMatch: Equatable, Sendable {
    /// Who may flip the next round.
    enum Flipper: String, CaseIterable, Sendable {
        /// Whoever taps first.
        case anyone
        /// Round-robin through the participants, with the starter last, so
        /// the person who asked the question doesn't flip first.
        case turns
        /// Only the person who started the match.
        case starter
    }

    struct Round: Equatable, Sendable {
        var result: CoinflipResult
        /// Index into `participants`, or `nil` if the flipper wasn't one of
        /// them (someone who joined the conversation later).
        var flipper: Int?
        /// The side the flipper called, in a match that `callsIt`.
        var call: CoinflipResult?

        /// Whether the call was right, or `nil` if there was no call.
        var calledIt: Bool? { call.map { $0 == result } }
    }

    static let bestOfRange = 1...21
    static let maxTitleLength = 60
    static let maxNameLength = 30
    static let maxParticipants = 32

    private(set) var title: String
    private(set) var headsName: String
    private(set) var tailsName: String
    /// Always odd, so a match can't end in a tie.
    private(set) var bestOf: Int
    private(set) var flipper: Flipper
    /// Whether whoever flips calls a side first.
    private(set) var callsIt: Bool
    /// The conversation's participant IDs when the match started, starter first.
    private(set) var participants: [UUID]
    private(set) var rounds: [Round] = []
    /// Turns skipped so far, in a match that takes `turns`.
    private(set) var skippedTurns = 0

    /// Makes a match with no rounds. Values that are out of range are brought
    /// into it: text is trimmed and shortened, blank names fall back to
    /// Heads and Tails, and `bestOf` is clamped and made odd.
    init(
        title: String = "",
        headsName: String = "",
        tailsName: String = "",
        bestOf: Int = 1,
        flipper: Flipper = .anyone,
        callsIt: Bool = false,
        participants: [UUID]
    ) {
        self.title = Self.clean(title, maxLength: Self.maxTitleLength)
        self.headsName = Self.clean(headsName, maxLength: Self.maxNameLength, blank: CoinflipResult.heads.defaultName)
        self.tailsName = Self.clean(tailsName, maxLength: Self.maxNameLength, blank: CoinflipResult.tails.defaultName)
        let clamped = min(max(bestOf, Self.bestOfRange.lowerBound), Self.bestOfRange.upperBound)
        self.bestOf = clamped.isMultiple(of: 2) ? clamped - 1 : clamped
        var seen = Set<UUID>()
        self.participants = Array(participants.filter { seen.insert($0).inserted }.prefix(Self.maxParticipants))
        // Without participants nobody could be the starter.
        self.flipper = self.participants.isEmpty ? .anyone : flipper
        self.callsIt = callsIt
    }

    /// A single flip by `person`, already flipped: what the quick-flip coin sends.
    static func quickFlip(by person: UUID, result: CoinflipResult = .random()) -> CoinflipMatch {
        var match = CoinflipMatch(flipper: .starter, participants: [person])
        match.flip(as: 0, result: result)
        return match
    }

    // MARK: Score

    var winsNeeded: Int { bestOf / 2 + 1 }

    func name(of side: CoinflipResult) -> String {
        switch side {
        case .heads: headsName
        case .tails: tailsName
        }
    }

    func wins(_ side: CoinflipResult) -> Int {
        rounds.count(where: { $0.result == side })
    }

    var winner: CoinflipResult? {
        CoinflipResult.allCases.first { wins($0) >= winsNeeded }
    }

    var isOver: Bool { winner != nil }

    // MARK: Turns

    func index(of participant: UUID) -> Int? {
        participants.firstIndex(of: participant)
    }

    /// Whose turn it is, or `nil` when anyone may flip or the match is over.
    var nextFlipper: Int? {
        guard !isOver else { return nil }
        switch flipper {
        case .anyone: return nil
        case .starter: return 0
        case .turns: return (rounds.count + skippedTurns + 1) % participants.count
        }
    }

    /// Whether `person` (an index into `participants`, or `nil` for someone
    /// the match doesn't know) may flip the next round.
    func canFlip(as person: Int?) -> Bool {
        guard !isOver else { return false }
        switch flipper {
        case .anyone:
            return true
        case .starter:
            return person == 0
        case .turns:
            // Someone the match doesn't know can always flip, so a match whose
            // participants have changed never gets stuck waiting for them.
            guard let person else { return true }
            return person == nextFlipper
        }
    }

    /// Whether `person` may flip the rest of the match in one go: in a match
    /// where nobody takes turns or calls a side, unless the next flip
    /// decides it whatever lands (both sides one win away).
    func canFlipAll(as person: Int?) -> Bool {
        guard canFlip(as: person), flipper != .turns, !callsIt else { return false }
        return CoinflipResult.allCases.contains { winsNeeded - wins($0) > 1 }
    }

    /// Whether the person whose turn it is can be skipped.
    var canSkipTurn: Bool {
        flipper == .turns && !isOver && participants.count > 1
    }

    // MARK: Changes

    /// Flips the next round. `call` is required in a match that `callsIt`
    /// and ignored otherwise.
    @discardableResult
    mutating func flip(as person: Int?, call: CoinflipResult? = nil, result: CoinflipResult = .random()) -> CoinflipResult {
        precondition(canFlip(as: person), "Check canFlip(as:) before flipping")
        precondition(!callsIt || call != nil, "This match needs a call before each flip")
        rounds.append(Round(result: result, flipper: person, call: callsIt ? call : nil))
        return result
    }

    /// Flips rounds until the match has a winner.
    mutating func flipAll(as person: Int?, results: () -> CoinflipResult = { .random() }) {
        precondition(canFlipAll(as: person), "Check canFlipAll(as:) before flipping them all")
        while !isOver {
            flip(as: person, result: results())
        }
    }

    /// The match as it stood after its first `count` rounds.
    func throughRound(_ count: Int) -> CoinflipMatch {
        var match = self
        match.rounds = Array(rounds.prefix(count))
        return match
    }

    mutating func skipTurn() {
        precondition(canSkipTurn, "Check canSkipTurn before skipping")
        skippedTurns += 1
    }

    /// A new match with the same question, names and rules.
    func rematch() -> CoinflipMatch {
        CoinflipMatch(
            title: title, headsName: headsName, tailsName: tailsName, bestOf: bestOf,
            flipper: flipper, callsIt: callsIt, participants: participants
        )
    }

    /// This match with `rounds` and `skippedTurns` put back, as read from a
    /// message, or `nil` if they can't belong to it: a round after the
    /// winner, a flipper who isn't a participant, or a call in a match
    /// without calls. Turn order isn't checked, because rounds by people
    /// the match doesn't know are allowed.
    func restoring(rounds: [Round], skippedTurns: Int) -> CoinflipMatch? {
        guard rounds.count <= bestOf, skippedTurns >= 0 else { return nil }
        var match = self
        match.skippedTurns = skippedTurns
        for round in rounds {
            guard !match.isOver,
                  round.flipper.map(participants.indices.contains) ?? true,
                  callsIt || round.call == nil
            else { return nil }
            match.rounds.append(round)
        }
        return match
    }

    private static func clean(_ text: String, maxLength: Int, blank: String = "") -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? blank : String(trimmed.prefix(maxLength))
    }
}

extension CoinflipResult {
    var opposite: CoinflipResult {
        switch self {
        case .heads: .tails
        case .tails: .heads
        }
    }

    /// "Heads" or "Tails": the side's name when a match doesn't rename it.
    var defaultName: String {
        switch self {
        case .heads: "Heads"
        case .tails: "Tails"
        }
    }
}
