import Testing
// Shared by the iOS and watchOS unit test targets.
#if os(watchOS)
@testable import Simply_Coinflip_Watch_App
#else
@testable import Simply_Coinflip
#endif

struct CoinflipSessionTests {
    @Test func startsEmpty() {
        let session = CoinflipSession()
        #expect(session.lastResult == nil)
        #expect(session.headsCount == 0)
        #expect(session.tailsCount == 0)
        #expect(session.totalCount == 0)
    }

    @Test func flipRecordsItsResult() {
        var session = CoinflipSession()
        let result = session.flip()
        #expect(session.lastResult == result)
        #expect(session.totalCount == 1)
    }

    @Test func flipsLandOnBothSides() {
        var session = CoinflipSession()
        for _ in 0..<200 { session.flip() }
        #expect(session.headsCount > 0)
        #expect(session.tailsCount > 0)
        #expect(session.totalCount == 200)
    }

    @Test func recordTalliesEachSide() {
        var session = CoinflipSession()
        session.record(.heads)
        session.record(.tails)
        session.record(.heads)
        #expect(session.headsCount == 2)
        #expect(session.tailsCount == 1)
        #expect(session.totalCount == 3)
        #expect(session.lastResult == .heads)
    }

    @Test func resetClearsResultAndTally() {
        var session = CoinflipSession()
        session.record(.heads)
        session.record(.tails)
        session.reset()
        #expect(session.lastResult == nil)
        #expect(session.totalCount == 0)
    }
}
