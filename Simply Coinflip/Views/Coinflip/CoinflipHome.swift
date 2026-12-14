import SwiftUI

/// The whole app: tap anywhere to flip, swipe to reset.
struct CoinflipHome: View {
    /// How long the coin stays in the air before its result is shown.
    private static let flipDuration: Duration = .seconds(1)

    @State private var session = CoinflipSession()
    @State private var reveal = CoinReveal()

    #if os(watchOS)
    private let layout = CoinflipLayout.watch
    #else
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var layout: CoinflipLayout { horizontalSizeClass == .regular ? .regular : .compact }
    #endif

    var body: some View {
        ZStack {
            CoinflipCoin(result: session.lastResult, isRevealed: reveal.isRevealed, layout: layout)
            CoinflipStatsStack(
                result: session.lastResult,
                headsCount: session.headsCount,
                tailsCount: session.tailsCount,
                isRevealed: reveal.isRevealed,
                layout: layout
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .onTapGesture(perform: flip)
        .background(.black)
        .foregroundStyle(.white)
        // Keep the swipe after `.background`: on watchOS it isn't recognised otherwise.
        .gesture(
            DragGesture(minimumDistance: layout.resetSwipeDistance)
                .onEnded { _ in reset() }
        )
        .preferredColorScheme(.dark)
    }

    /// Flips the coin. The result is revealed after the flip animation;
    /// tapping again mid-flip reveals the new result straight away (see
    /// `CoinReveal`).
    private func flip() {
        // Start hiding before recording the flip. `withAnimation` first commits
        // any pending changes, so flipping first would draw the new result for
        // a frame before the coin goes up.
        let flipID = withAnimation(.default) { reveal.flip() }
        session.flip()
        guard let flipID else { return }
        Task {
            try? await Task.sleep(for: Self.flipDuration)
            withAnimation { reveal.land(flipID) }
        }
    }

    /// Clears the session. The text resets instantly; the coin fades back to
    /// its idle colour (see `CoinflipCoin`).
    private func reset() {
        session.reset()
        reveal.reset()
    }
}

#Preview {
    CoinflipHome()
}
