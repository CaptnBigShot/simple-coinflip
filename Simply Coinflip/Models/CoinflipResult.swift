/// The side a flipped coin lands on.
enum CoinflipResult: CaseIterable, Sendable {
    case heads
    case tails

    static func random() -> CoinflipResult {
        Bool.random() ? .heads : .tails
    }
}
