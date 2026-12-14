import Testing
// Shared by the iOS and watchOS unit test targets.
#if os(watchOS)
@testable import Simply_Coinflip_Watch_App
#else
@testable import Simply_Coinflip
#endif

struct CoinRevealTests {
    @Test func flipHidesUntilItLands() throws {
        var reveal = CoinReveal()
        let idID = reveal.flip()
        let id = try #require(idID)
        #expect(!reveal.isRevealed)

        reveal.land(id)
        #expect(reveal.isRevealed)
    }

    @Test func tapMidFlipRevealsImmediately() {
        var reveal = CoinReveal()
        _ = reveal.flip()

        #expect(reveal.flip() == nil)
        #expect(reveal.isRevealed)
    }

    /// The original bug: an earlier flip's timer firing during a later flip.
    @Test func staleLandingDoesNotAffectLaterFlip() throws {
        var reveal = CoinReveal()
        let firstID = reveal.flip()
        let first = try #require(firstID)
        _ = reveal.flip() // quick second tap: revealed
        let thirdID = reveal.flip() // third tap: in the air again
        let third = try #require(thirdID)

        reveal.land(first)
        #expect(!reveal.isRevealed)

        reveal.land(third)
        #expect(reveal.isRevealed)
    }

    @Test func staleLandingAfterQuickTapKeepsResultShowing() throws {
        var reveal = CoinReveal()
        let firstID = reveal.flip()
        let first = try #require(firstID)
        _ = reveal.flip()

        reveal.land(first)
        #expect(reveal.isRevealed)
    }

    @Test func resetAbandonsFlipInProgress() throws {
        var reveal = CoinReveal()
        let abandonedID = reveal.flip()
        let abandoned = try #require(abandonedID)
        reveal.reset()
        #expect(reveal.isRevealed)

        _ = reveal.flip()
        reveal.land(abandoned)
        #expect(!reveal.isRevealed)
    }
}
