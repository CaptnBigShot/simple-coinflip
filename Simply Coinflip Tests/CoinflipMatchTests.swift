import Foundation
import Testing
// Shared by the iOS and watchOS unit test targets.
#if os(watchOS)
@testable import Simply_Coinflip_Watch_App
#else
@testable import Simply_Coinflip
#endif

private let ann = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
private let bob = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
private let cat = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!

struct CoinflipMatchTests {
    // MARK: Normalisation

    @Test func trimsTextAndFallsBackToDefaultNames() {
        let match = CoinflipMatch(title: "  Pizza?\n", headsName: "   ", tailsName: "", participants: [])
        #expect(match.title == "Pizza?")
        #expect(match.headsName == "Heads")
        #expect(match.tailsName == "Tails")
    }

    @Test func longTextIsTruncated() {
        let match = CoinflipMatch(
            title: String(repeating: "t", count: 100),
            headsName: String(repeating: "h", count: 100),
            tailsName: String(repeating: "s", count: 100),
            participants: []
        )
        #expect(match.title.count == CoinflipMatch.maxTitleLength)
        #expect(match.headsName.count == CoinflipMatch.maxNameLength)
        #expect(match.tailsName.count == CoinflipMatch.maxNameLength)
    }

    @Test(arguments: [(0, 1), (1, 1), (2, 1), (3, 3), (4, 3), (21, 21), (22, 21), (100, 21), (-5, 1)])
    func bestOfIsClampedAndMadeOdd(input: Int, expected: Int) {
        #expect(CoinflipMatch(bestOf: input, participants: []).bestOf == expected)
    }

    @Test func duplicateParticipantsAreRemovedKeepingOrder() {
        let match = CoinflipMatch(participants: [bob, ann, bob, cat, ann])
        #expect(match.participants == [bob, ann, cat])
    }

    @Test func participantsAreCutAtTheMaximum() {
        let many = (0..<40).map { _ in UUID() }
        let match = CoinflipMatch(participants: many)
        #expect(match.participants == Array(many.prefix(CoinflipMatch.maxParticipants)))
    }

    @Test(arguments: [CoinflipMatch.Flipper.turns, .starter])
    func flipperWithoutParticipantsBecomesAnyone(flipper: CoinflipMatch.Flipper) {
        #expect(CoinflipMatch(flipper: flipper, participants: []).flipper == .anyone)
    }

    @Test func flipperIsKeptWithParticipants() {
        #expect(CoinflipMatch(flipper: .turns, participants: [ann]).flipper == .turns)
    }

    // MARK: Scoring

    @Test func bestOfThreeEndsAtTwoWins() {
        var match = CoinflipMatch(bestOf: 3, participants: [])
        #expect(match.winsNeeded == 2)
        match.flip(as: nil, result: .heads)
        match.flip(as: nil, result: .tails)
        #expect(match.winner == nil)
        match.flip(as: nil, result: .tails)
        #expect(match.winner == .tails)
        #expect(match.wins(.heads) == 1)
        #expect(match.wins(.tails) == 2)
        #expect(match.isOver)
    }

    @Test func bestOfOneEndsAfterOneFlip() {
        var match = CoinflipMatch(participants: [])
        #expect(match.winner == nil)
        match.flip(as: nil, result: .heads)
        #expect(match.winner == .heads)
    }

    @Test func nobodyCanFlipAfterAWinner() {
        var match = CoinflipMatch(participants: [ann])
        match.flip(as: 0, result: .tails)
        #expect(!match.canFlip(as: 0))
        #expect(!match.canFlip(as: nil))
        #expect(match.nextFlipper == nil)
    }

    // MARK: Turns

    @Test func starterGoesLastInTurns() {
        var match = CoinflipMatch(bestOf: 21, flipper: .turns, participants: [ann, bob, cat])
        var order: [Int] = []
        for _ in 0..<4 {
            let next = match.nextFlipper!
            order.append(next)
            match.flip(as: next, result: match.rounds.count.isMultiple(of: 2) ? .heads : .tails)
        }
        #expect(order == [1, 2, 0, 1])
    }

    @Test func onlyTheNextPersonCanFlipInTurns() {
        let match = CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann, bob, cat])
        #expect(!match.canFlip(as: 0))
        #expect(match.canFlip(as: 1))
        #expect(!match.canFlip(as: 2))
    }

    @Test func unknownPersonCanAlwaysFlipInTurns() {
        let match = CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann, bob])
        #expect(match.canFlip(as: nil))
    }

    @Test func skippingATurnAdvancesToTheNextPerson() {
        var match = CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann, bob, cat])
        #expect(match.nextFlipper == 1)
        match.skipTurn()
        #expect(match.skippedTurns == 1)
        #expect(match.nextFlipper == 2)
        #expect(match.rounds.isEmpty)
    }

    @Test func canSkipOnlyInTurnsWithSeveralPeopleAndNoWinner() {
        #expect(CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann, bob]).canSkipTurn)
        #expect(!CoinflipMatch(bestOf: 3, flipper: .anyone, participants: [ann, bob]).canSkipTurn)
        #expect(!CoinflipMatch(bestOf: 3, flipper: .starter, participants: [ann, bob]).canSkipTurn)
    }

    @Test func aOnePersonTurnsMatchCannotSkipAndAlwaysIsThatPersonsTurn() {
        var match = CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann])
        #expect(!match.canSkipTurn)
        #expect(match.nextFlipper == 0)
        match.flip(as: 0, result: .heads)
        #expect(match.nextFlipper == 0)
    }

    @Test func cannotSkipAfterTheMatchIsOver() {
        var match = CoinflipMatch(flipper: .turns, participants: [ann, bob])
        match.flip(as: 1, result: .heads)
        #expect(!match.canSkipTurn)
    }

    // MARK: Who may flip

    @Test func onlyTheStarterFlipsInStarterMode() {
        let match = CoinflipMatch(flipper: .starter, participants: [ann, bob])
        #expect(match.canFlip(as: 0))
        #expect(!match.canFlip(as: 1))
        #expect(!match.canFlip(as: nil))
    }

    @Test func everyoneFlipsInAnyoneMode() {
        let match = CoinflipMatch(flipper: .anyone, participants: [ann, bob])
        #expect(match.canFlip(as: 0))
        #expect(match.canFlip(as: 1))
        #expect(match.canFlip(as: nil))
        #expect(match.nextFlipper == nil)
    }

    // MARK: Flip all

    @Test func flipAllFlipsUntilThereIsAWinner() {
        var match = CoinflipMatch(bestOf: 5, participants: [ann, bob])
        var results: [CoinflipResult] = [.heads, .tails, .heads, .tails, .tails]
        match.flipAll(as: 1) { results.removeFirst() }
        #expect(match.winner == .tails)
        #expect(match.rounds.count == 5)
        #expect(match.rounds.allSatisfy { $0.flipper == 1 })
        #expect(results.isEmpty)
    }

    @Test func flipAllNeedsMoreThanOneFlipLeft() {
        var match = CoinflipMatch(bestOf: 3, participants: [ann])
        #expect(match.canFlipAll(as: 0))
        match.flip(as: 0, result: .heads)
        // Heads needs one more win, but Tails needs two.
        #expect(match.canFlipAll(as: 0))
        match.flip(as: 0, result: .tails)
        #expect(!match.canFlipAll(as: 0), "One flip decides it: that's just Flip")
        #expect(!CoinflipMatch(bestOf: 1, participants: [ann]).canFlipAll(as: 0))
    }

    @Test func flipAllIsOnlyForMatchesWithoutTurnsOrCalls() {
        #expect(CoinflipMatch(bestOf: 3, flipper: .anyone, participants: [ann, bob]).canFlipAll(as: 1))
        #expect(CoinflipMatch(bestOf: 3, flipper: .starter, participants: [ann, bob]).canFlipAll(as: 0))
        #expect(!CoinflipMatch(bestOf: 3, flipper: .starter, participants: [ann, bob]).canFlipAll(as: 1))
        #expect(!CoinflipMatch(bestOf: 3, flipper: .turns, participants: [ann, bob]).canFlipAll(as: 1))
        #expect(!CoinflipMatch(bestOf: 3, callsIt: true, participants: [ann, bob]).canFlipAll(as: 0))
    }

    @Test func throughRoundGoesBackToAnEarlierRound() {
        var match = CoinflipMatch(bestOf: 5, participants: [ann])
        var results: [CoinflipResult] = [.heads, .tails, .heads, .heads]
        match.flipAll(as: 0) { results.removeFirst() }
        #expect(match.throughRound(2).rounds.map(\.result) == [.heads, .tails])
        #expect(match.throughRound(4) == match)
        #expect(match.throughRound(0).rounds.isEmpty)
    }

    // MARK: Calls

    @Test func callIsRecordedWhenTheMatchCallsIt() {
        var match = CoinflipMatch(callsIt: true, participants: [])
        match.flip(as: nil, call: .heads, result: .tails)
        #expect(match.rounds.first?.call == .heads)
    }

    @Test func callIsIgnoredWhenTheMatchDoesNotCallIt() {
        var match = CoinflipMatch(callsIt: false, participants: [])
        match.flip(as: nil, call: .heads, result: .tails)
        #expect(match.rounds.first?.call == nil)
    }

    @Test func calledItReflectsTheCall() {
        #expect(CoinflipMatch.Round(result: .heads, flipper: nil, call: .heads).calledIt == true)
        #expect(CoinflipMatch.Round(result: .heads, flipper: nil, call: .tails).calledIt == false)
        #expect(CoinflipMatch.Round(result: .heads, flipper: nil, call: nil).calledIt == nil)
    }

    // MARK: Rematch and quick flip

    @Test func rematchKeepsSettingsAndClearsProgress() {
        var match = CoinflipMatch(
            title: "Dinner?", headsName: "Burgers", tailsName: "Shawarma", bestOf: 5,
            flipper: .turns, callsIt: true, participants: [ann, bob]
        )
        match.skipTurn()
        match.flip(as: 0, call: .heads, result: .heads)
        let again = match.rematch()
        #expect(again.rounds.isEmpty)
        #expect(again.skippedTurns == 0)
        #expect(again == CoinflipMatch(
            title: "Dinner?", headsName: "Burgers", tailsName: "Shawarma", bestOf: 5,
            flipper: .turns, callsIt: true, participants: [ann, bob]
        ))
    }

    @Test func quickFlipIsOneFlipAlreadyWonByTheResult() {
        let match = CoinflipMatch.quickFlip(by: ann, result: .tails)
        #expect(match.bestOf == 1)
        #expect(match.winner == .tails)
        #expect(match.participants == [ann])
        #expect(match.rounds == [.init(result: .tails, flipper: 0, call: nil)])
    }

    // MARK: Restoring

    private let base = CoinflipMatch(bestOf: 3, callsIt: true, participants: [ann, bob])

    @Test func restoringAcceptsValidRounds() {
        let rounds: [CoinflipMatch.Round] = [
            .init(result: .heads, flipper: 0, call: .heads),
            .init(result: .tails, flipper: nil, call: nil),
        ]
        let restored = base.restoring(rounds: rounds, skippedTurns: 2)
        #expect(restored?.rounds == rounds)
        #expect(restored?.skippedTurns == 2)
    }

    @Test func restoringRejectsARoundAfterTheWinner() {
        let rounds: [CoinflipMatch.Round] = [
            .init(result: .heads, flipper: 0, call: .heads),
            .init(result: .heads, flipper: 1, call: .heads),
            .init(result: .tails, flipper: 0, call: .heads),
        ]
        #expect(base.restoring(rounds: rounds, skippedTurns: 0) == nil)
    }

    @Test(arguments: [2, 5, -1])
    func restoringRejectsAFlipperOutOfRange(index: Int) {
        let rounds = [CoinflipMatch.Round(result: .heads, flipper: index, call: .heads)]
        #expect(base.restoring(rounds: rounds, skippedTurns: 0) == nil)
    }

    @Test func restoringRejectsACallInAMatchWithoutCalls() {
        let match = CoinflipMatch(bestOf: 3, callsIt: false, participants: [ann])
        let rounds = [CoinflipMatch.Round(result: .heads, flipper: 0, call: .heads)]
        #expect(match.restoring(rounds: rounds, skippedTurns: 0) == nil)
    }

    @Test func restoringRejectsMoreRoundsThanBestOf() {
        let match = CoinflipMatch(bestOf: 1, participants: [])
        let rounds = Array(repeating: CoinflipMatch.Round(result: .heads, flipper: nil), count: 2)
        #expect(match.restoring(rounds: rounds, skippedTurns: 0) == nil)
    }

    @Test func restoringRejectsNegativeSkips() {
        #expect(base.restoring(rounds: [], skippedTurns: -1) == nil)
    }

    @Test func restoringAcceptsUnknownFlippers() {
        let rounds = [CoinflipMatch.Round(result: .heads, flipper: nil, call: .tails)]
        #expect(base.restoring(rounds: rounds, skippedTurns: 0)?.rounds == rounds)
    }
}

// The match screens are iOS-only.
#if os(iOS)
struct MessagesScreenTests {
    private let start = CoinflipMatch(bestOf: 3, participants: [ann])

    private func flippedMatch(_ times: Int) -> CoinflipMatch {
        var match = start
        for _ in 0..<times { match.flip(as: 0, result: .heads) }
        return match
    }

    @Test func reopeningTheShowingMatchKeepsItsScreen() {
        // Messages selects the bubble just sent: the coin must stay in the air.
        let opening = MessagesScreen.Content.opening(.success(flippedMatch(1)), isOpenSession: true, showing: .match(flippedMatch(1)))
        #expect(opening.content == .match(flippedMatch(1)))
        #expect(!opening.startsAfresh)
    }

    @Test func reopeningKeepsTheNewerFlip() {
        let older = MessagesScreen.Content.opening(.success(flippedMatch(1)), isOpenSession: true, showing: .match(flippedMatch(2)))
        #expect(older.content == .match(flippedMatch(2)))
        let newer = MessagesScreen.Content.opening(.success(flippedMatch(2)), isOpenSession: true, showing: .match(flippedMatch(1)))
        #expect(newer.content == .match(flippedMatch(2)))
        #expect(!newer.startsAfresh)
    }

    @Test func anotherMatchStartsAfresh() {
        let opening = MessagesScreen.Content.opening(.success(start), isOpenSession: false, showing: .match(flippedMatch(1)))
        #expect(opening.content == .match(start))
        #expect(opening.startsAfresh)
    }

    @Test func theSameMatchFromTheComposerOrDrawerStartsAfresh() {
        for showing in [MessagesScreen.Content.composer, .quickFlip] {
            let opening = MessagesScreen.Content.opening(.success(start), isOpenSession: true, showing: showing)
            #expect(opening.startsAfresh)
        }
    }

    @Test func anUnreadableBubbleStartsAfresh() {
        let opening = MessagesScreen.Content.opening(.failure(.invalid), isOpenSession: true, showing: .match(start))
        #expect(opening.content == .unreadable(.invalid))
        #expect(opening.startsAfresh)
    }
}
#endif
