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

private let base = "https://captnbigshot.github.io/simple-coinflip/"

/// A link with the given fragment, written by hand.
private func url(_ fragment: String) -> URL {
    URL(string: base + "#" + fragment)!
}

private func fragmentOf(_ match: CoinflipMatch) -> String? {
    URLComponents(url: match.link, resolvingAgainstBaseURL: false)?.percentEncodedFragment
}

struct CoinflipMatchLinkTests {
    // MARK: Round trips

    @Test func quickFlipRoundTrips() throws {
        let match = CoinflipMatch.quickFlip(by: ann, result: .tails)
        #expect(try CoinflipMatch(link: match.link) == match)
    }

    @Test func defaultMatchWithNoRoundsRoundTrips() throws {
        let match = CoinflipMatch(participants: [])
        #expect(try CoinflipMatch(link: match.link) == match)
    }

    @Test func fullyLoadedMatchRoundTrips() throws {
        let match = CoinflipMatch(
            title: "Dinner & drinks = #1 100% + more? \u{1F355} \u{041F}\u{0438}\u{0446}\u{0446}\u{0430} \u{5BFF}\u{53F8}",
            headsName: "Burgers & fries", tailsName: "Shawarma #2",
            bestOf: 5, flipper: .turns, callsIt: true, participants: [ann, bob, cat]
        )
        let rounds: [CoinflipMatch.Round] = [
            .init(result: .heads, flipper: 1, call: .heads),
            .init(result: .tails, flipper: nil, call: nil),
            .init(result: .tails, flipper: 0, call: .heads),
            .init(result: .heads, flipper: 2, call: .tails),
        ]
        let loaded = try #require(match.restoring(rounds: rounds, skippedTurns: 3))
        #expect(try CoinflipMatch(link: loaded.link) == loaded)
    }

    @Test func matchPlayedWithFlipRoundTrips() throws {
        var match = CoinflipMatch(bestOf: 3, flipper: .turns, callsIt: true, participants: [ann, bob])
        match.flip(as: 1, call: .tails, result: .tails)
        match.skipTurn()
        match.flip(as: 1, call: .heads, result: .heads)
        #expect(try CoinflipMatch(link: match.link) == match)
    }

    // MARK: Shape

    @Test func linkIsOnTheSupportPageWithTheMatchInTheFragment() {
        let link = CoinflipMatch.quickFlip(by: ann, result: .heads).link
        #expect(link.absoluteString.hasPrefix(base + "#"))
        let components = URLComponents(url: link, resolvingAgainstBaseURL: false)
        #expect(components?.query == nil)
        #expect(components?.fragment?.isEmpty == false)
    }

    @Test func defaultMatchFragmentIsJustTheVersion() {
        #expect(fragmentOf(CoinflipMatch(participants: [])) == "v=1")
    }

    @Test func participantsAreTheOnlyExtraForAnOtherwiseDefaultMatch() {
        let match = CoinflipMatch(participants: [ann, bob])
        #expect(fragmentOf(match) == "v=1&p=\(ann.uuidString),\(bob.uuidString)")
    }

    @Test func specialCharactersAreEncodedInTheFragment() throws {
        let match = CoinflipMatch(title: "a&b=c#d%e+f g", participants: [])
        let encoded = try #require(fragmentOf(match))
        #expect(encoded == "v=1&t=a%26b%3Dc%23d%25e%2Bf%20g")
    }

    // MARK: Rejection

    @Test func missingFragmentIsInvalid() {
        let link = URL(string: base)!
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: link) }
    }

    @Test(arguments: [
        "n=3",
        "v=x",
        "v=",
        "v=0",
        "v=1&v=1",
        "v=1&n",
        "v=1&n=2",
        "v=1&n=4",
        "v=1&n=0",
        "v=1&n=23",
        "v=1&n=x",
        "v=1&w=x",
        "v=1&w=",
        "v=1&c=2",
        "v=1&c=0",
        "v=1&w=t",
        "v=1&w=s",
        "v=1&p=nonsense",
        "v=1&p=\(UUID().uuidString),",
        "v=1&p=\(UUID(uuidString: "00000000-0000-0000-0000-000000000001")!.uuidString),00000000-0000-0000-0000-000000000001",
        "v=1&n=3&r=HX&b=-,-",
        "v=1&n=3&r=h&b=-",
        "v=1&n=3&r=&b=",
        "v=1&n=5&r=HT&b=-",
        "v=1&n=5&r=HT&b=-,-,-",
        "v=1&n=5&c=1&r=HT&b=-,-&k=H",
        "v=1&n=5&c=1&r=HT&b=-,-&k=HX",
        "v=1&n=5&r=H&b=0",
        "v=1&n=5&b=-",
        "v=1&n=5&c=1&k=H",
        "v=1&n=3&r=HH&b=-,-&o=1&k=HT",
        "v=1&r=HT&b=-,-",
        "v=1&n=3&r=HHT&b=-,-,-",
        "v=1&n=3&r=H&b=-&c=0",
        "v=1&n=3&r=H&b=-&k=H",
        "v=1&o=-1",
        "v=1&n=+3",
        "v=1&n=-3",
        "v=1&o=99999",
        "v=1&n=00003",
        "v=1&n=%EF%BC%93",
    ])
    func malformedLinksAreInvalid(fragment: String) {
        let link = url(fragment)
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: link) }
    }

    @Test func turnsAndStarterNeedParticipants() {
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: url("v=1&w=t")) }
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: url("v=1&w=s")) }
    }

    @Test func thirtyThreeParticipantsAreInvalid() {
        let ids = (1...33).map { String(format: "00000000-0000-0000-0000-%012d", $0) }
        let link = url("v=1&p=" + ids.joined(separator: ","))
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: link) }
    }

    @Test func thirtyTwoParticipantsAreValid() throws {
        let ids = (1...32).map { String(format: "00000000-0000-0000-0000-%012d", $0) }
        let match = try CoinflipMatch(link: url("v=1&p=" + ids.joined(separator: ",")))
        #expect(match.participants.count == 32)
    }

    @Test func flipperIndexOutOfRangeIsInvalid() {
        let link = url("v=1&n=3&p=\(ann.uuidString)&r=H&b=1")
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: link) }
    }

    @Test func roundsContinuingAfterTheWinnerAreInvalid() {
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: url("v=1&r=HT&b=-,-")) }
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: url("v=1&n=3&r=HHT&b=-,-,-")) }
    }

    @Test func aCallWithoutCallsOnIsInvalid() {
        let link = url("v=1&n=3&r=H&b=-&k=H")
        #expect(throws: MatchLinkError.invalid) { try CoinflipMatch(link: link) }
    }

    @Test func newerVersionIsReportedAsSuch() {
        #expect(throws: MatchLinkError.newerVersion) { try CoinflipMatch(link: url("v=2")) }
        #expect(throws: MatchLinkError.newerVersion) { try CoinflipMatch(link: url("v=2&anything=goes")) }
    }

    @Test func validHandWrittenLinkIsRead() throws {
        let match = try CoinflipMatch(link: url("v=1&t=Hi&n=3&w=t&c=1&p=\(ann.uuidString),\(bob.uuidString)&r=HT&b=1,-&k=H-&o=1"))
        #expect(match.title == "Hi")
        #expect(match.bestOf == 3)
        #expect(match.flipper == .turns)
        #expect(match.callsIt)
        #expect(match.participants == [ann, bob])
        #expect(match.rounds == [
            .init(result: .heads, flipper: 1, call: .heads),
            .init(result: .tails, flipper: nil, call: nil),
        ])
        #expect(match.skippedTurns == 1)
    }
}
