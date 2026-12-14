/// The coin and its running tally for the current session.
struct CoinflipSession {
    /// The most recent result, or `nil` before the first flip (and after a reset).
    private(set) var lastResult: CoinflipResult?
    private(set) var headsCount = 0
    private(set) var tailsCount = 0

    var totalCount: Int { headsCount + tailsCount }

    /// Flips the coin and records the result.
    @discardableResult
    mutating func flip() -> CoinflipResult {
        let result = CoinflipResult.random()
        record(result)
        return result
    }

    /// Records a result as if the coin had landed on it.
    mutating func record(_ result: CoinflipResult) {
        lastResult = result
        switch result {
        case .heads: headsCount += 1
        case .tails: tailsCount += 1
        }
    }

    /// Clears the result and the tally.
    mutating func reset() {
        self = CoinflipSession()
    }
}
