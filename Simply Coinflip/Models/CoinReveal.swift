/// Tracks whether the coin's result is showing or the coin is in the air.
///
/// A tap while the coin is showing starts a flip, which `land(_:)` ends once
/// the animation is over. A tap while the coin is already in the air lands it
/// straight away, so rapid taps get instant results. Each flip has an ID, and
/// a late `land(_:)` call for a flip that a later tap or reset has superseded
/// is ignored, so it can't cut a newer flip short.
struct CoinReveal {
    private(set) var isRevealed = true
    private var currentFlipID = 0

    /// Handles a tap. Returns the ID to pass to `land(_:)` when the flip
    /// animation finishes, or `nil` if the result was revealed immediately.
    mutating func flip() -> Int? {
        currentFlipID += 1
        isRevealed.toggle()
        return isRevealed ? nil : currentFlipID
    }

    /// Reveals the result of flip `id`, unless something has happened since.
    mutating func land(_ id: Int) {
        guard id == currentFlipID else { return }
        isRevealed = true
    }

    /// Shows the coin and abandons any flip in progress.
    mutating func reset() {
        currentFlipID += 1
        isRevealed = true
    }
}
