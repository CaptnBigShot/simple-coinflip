import SwiftUI

/// Size-dependent metrics for the coinflip screen.
struct CoinflipLayout {
    var symbolFont: Font
    var statsFont: Font
    /// Moves the coin down (positive) or up (negative) relative to the stats row.
    var coinTopPadding: CGFloat
    var statsPadding: CGFloat
    /// How far a drag must travel to count as a reset swipe, so a slightly
    /// sloppy tap doesn't wipe the session.
    var resetSwipeDistance: CGFloat

    /// iPhone, or iPad in a narrow multitasking window.
    static let compact = CoinflipLayout(
        symbolFont: .system(size: 70),
        statsFont: .largeTitle,
        coinTopPadding: 20,
        statsPadding: 20,
        resetSwipeDistance: 30
    )

    /// Full-width iPad.
    static let regular = CoinflipLayout(
        symbolFont: .system(size: 70),
        statsFont: .largeTitle,
        coinTopPadding: -20,
        statsPadding: 0,
        resetSwipeDistance: 30
    )

    static let watch = CoinflipLayout(
        symbolFont: .largeTitle,
        statsFont: .body,
        coinTopPadding: -20,
        statsPadding: 0,
        resetSwipeDistance: 10
    )
}
