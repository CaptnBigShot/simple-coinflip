import SwiftUI

/// The glowing coin. While it's in the air it swells and fades to the idle
/// gradient; once revealed it takes on the result's colour and symbol.
struct CoinflipCoin: View {
    let result: CoinflipResult?
    let isRevealed: Bool
    let layout: CoinflipLayout

    var body: some View {
        ZStack {
            Circle()
                .fill(AnyShapeStyle(gradient))
                .stroke(.white, lineWidth: 2)
                .scaleEffect(isRevealed ? 1 : 2.8)
                // Fades the colour in on the first flip and back out on reset.
                .animation(.easeInOut(duration: 1), value: result == nil)
                .blur(radius: 20)
                .padding(.top, layout.coinTopPadding)
                .padding(.horizontal, 20)

            if isRevealed {
                Text(Image(systemName: result?.symbolName ?? CoinflipResult.idleSymbolName))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, layout.coinTopPadding)
                    .accessibilityLabel(result?.title ?? "Coin")
                    .accessibilityIdentifier("CoinflipResultIcon")
            }
        }
        .font(layout.symbolFont)
        .frame(maxWidth: 500)
    }

    private var gradient: LinearGradient {
        guard isRevealed, let result else { return CoinflipResult.idleGradient }
        return result.gradient
    }
}

#Preview("Heads") {
    CoinflipCoin(result: .heads, isRevealed: true, layout: .compact)
        .background(.black)
}

#Preview("In the air") {
    CoinflipCoin(result: .tails, isRevealed: false, layout: .compact)
        .background(.black)
}
