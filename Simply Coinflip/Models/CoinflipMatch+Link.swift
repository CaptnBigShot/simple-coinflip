import Foundation

/// Why a message's URL couldn't be read as a match.
enum MatchLinkError: Error, Equatable {
    /// It was written by a newer version of the app.
    case newerVersion
    /// It isn't a match, or it was damaged or tampered with.
    case invalid
}

/// A match is written into its message's URL, so the message carries the whole
/// match and nothing is stored anywhere else.
///
/// The match goes in the URL's fragment, as `key=value` pairs, so it is never
/// sent to a server. A device that can't run the Messages extension (a Mac)
/// opens the URL in a browser, which shows the support page.
///
/// Keys, all optional except `v`:
/// - `v` format version
/// - `t` title, `h` heads name, `s` tails name
/// - `n` best of, `w` who flips (`a` anyone, `t` turns, `s` starter), `c` `1` if calls are on
/// - `p` participant IDs, comma-separated, starter first
/// - `r` rounds (`H`/`T`), `b` each round's flipper (an index into `p`, or `-`),
///   `k` each round's call (`H`/`T`/`-`), `o` skipped turns
extension CoinflipMatch {
    static let linkVersion = 1
    static let linkBase = URL(string: "https://captnbigshot.github.io/simple-coinflip/")!

    var link: URL {
        var fields: [(String, String)] = [("v", String(Self.linkVersion))]
        if !title.isEmpty { fields.append(("t", title)) }
        if headsName != CoinflipResult.heads.defaultName { fields.append(("h", headsName)) }
        if tailsName != CoinflipResult.tails.defaultName { fields.append(("s", tailsName)) }
        if bestOf != 1 { fields.append(("n", String(bestOf))) }
        if flipper != .anyone { fields.append(("w", flipper.linkCode)) }
        if callsIt { fields.append(("c", "1")) }
        if !participants.isEmpty { fields.append(("p", participants.map(\.uuidString).joined(separator: ","))) }
        if !rounds.isEmpty {
            fields.append(("r", String(rounds.map(\.result.linkCode))))
            fields.append(("b", rounds.map { $0.flipper.map(String.init) ?? "-" }.joined(separator: ",")))
            if callsIt { fields.append(("k", String(rounds.map { $0.call?.linkCode ?? "-" }))) }
        }
        if skippedTurns > 0 { fields.append(("o", String(skippedTurns))) }

        let fragment = fields.map { "\($0)=\(Self.encode($1))" }.joined(separator: "&")
        var components = URLComponents(url: Self.linkBase, resolvingAgainstBaseURL: false)!
        components.percentEncodedFragment = fragment
        return components.url!
    }

    /// Reads a match from a message's URL. The URL comes from another device,
    /// so anything out of range is rejected rather than trusted.
    init(link: URL) throws(MatchLinkError) {
        guard let fragment = URLComponents(url: link, resolvingAgainstBaseURL: false)?.percentEncodedFragment
        else { throw .invalid }

        var fields: [String: String] = [:]
        for pair in fragment.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2,
                  let key = parts[0].removingPercentEncoding,
                  let value = parts[1].removingPercentEncoding,
                  fields.updateValue(value, forKey: key) == nil // no repeated keys
            else { throw .invalid }
        }

        guard let version = fields["v"].flatMap(Int.init) else { throw .invalid }
        guard version <= Self.linkVersion else { throw .newerVersion }
        guard version == Self.linkVersion else { throw .invalid }

        let bestOf = try fields["n"].map(Self.int) ?? 1
        guard Self.bestOfRange.contains(bestOf), !bestOf.isMultiple(of: 2) else { throw .invalid }

        let flipper = try fields["w"].map { code throws(MatchLinkError) in
            guard let flipper = Flipper(linkCode: code) else { throw .invalid }
            return flipper
        } ?? .anyone

        let callsIt: Bool
        switch fields["c"] {
        case nil: callsIt = false
        case "1": callsIt = true
        default: throw .invalid
        }

        let participants = try (fields["p"]?.split(separator: ",", omittingEmptySubsequences: false) ?? [])
            .map { id throws(MatchLinkError) in
                guard let uuid = UUID(uuidString: String(id)) else { throw .invalid }
                return uuid
            }
        guard participants.count <= Self.maxParticipants, Set(participants).count == participants.count,
              flipper == .anyone || !participants.isEmpty
        else { throw .invalid }

        let rounds = try Self.rounds(results: fields["r"], flippers: fields["b"], calls: fields["k"])
        let skipped = try fields["o"].map(Self.int) ?? 0

        let match = CoinflipMatch(
            title: fields["t"] ?? "", headsName: fields["h"] ?? "", tailsName: fields["s"] ?? "",
            bestOf: bestOf, flipper: flipper, callsIt: callsIt, participants: participants
        )
        guard let restored = match.restoring(rounds: rounds, skippedTurns: skipped) else { throw .invalid }
        self = restored
    }

    private static func rounds(results: String?, flippers: String?, calls: String?) throws(MatchLinkError) -> [Round] {
        guard let results else {
            guard flippers == nil, calls == nil else { throw .invalid }
            return []
        }
        let sides = try results.map { code throws(MatchLinkError) in
            guard let side = CoinflipResult(linkCode: code) else { throw .invalid }
            return side
        }
        let flipperIndexes = try (flippers ?? "").split(separator: ",", omittingEmptySubsequences: false)
            .map { code throws(MatchLinkError) -> Int? in
                code == "-" ? nil : try int(String(code))
            }
        let callSides = try (calls ?? String(repeating: "-", count: sides.count))
            .map { code throws(MatchLinkError) -> CoinflipResult? in
                if code == "-" { return nil }
                guard let side = CoinflipResult(linkCode: code) else { throw .invalid }
                return side
            }
        guard !sides.isEmpty, flipperIndexes.count == sides.count, callSides.count == sides.count
        else { throw .invalid }
        return sides.indices.map { Round(result: sides[$0], flipper: flipperIndexes[$0], call: callSides[$0]) }
    }

    /// Up to four plain digits: nothing in a match is bigger. `Int` alone
    /// would also accept signs, as in `+3` or `-1`.
    private static func int(_ text: String) throws(MatchLinkError) -> Int {
        guard (1...4).contains(text.count), text.allSatisfy({ $0.isASCII && $0.isNumber }), let value = Int(text)
        else { throw .invalid }
        return value
    }

    /// Percent-encodes everything but unreserved characters and the commas
    /// that separate lists, so `&`, `=` and `#` in a title can't break the
    /// fragment apart. A comma in a title is harmless: only lists are split.
    private static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    private static let unreserved = CharacterSet(charactersIn:
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~,")
}

private extension CoinflipMatch.Flipper {
    var linkCode: String {
        switch self {
        case .anyone: "a"
        case .turns: "t"
        case .starter: "s"
        }
    }

    init?(linkCode: String) {
        guard let flipper = Self.allCases.first(where: { $0.linkCode == linkCode }) else { return nil }
        self = flipper
    }
}

private extension CoinflipResult {
    var linkCode: Character {
        switch self {
        case .heads: "H"
        case .tails: "T"
        }
    }

    init?(linkCode: Character) {
        switch linkCode {
        case "H": self = .heads
        case "T": self = .tails
        default: return nil
        }
    }
}
