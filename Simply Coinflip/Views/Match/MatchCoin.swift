import SwiftUI

/// A round coin showing a side of a match, or the idle coin before the first
/// flip and while the coin is in the air.
///
/// It has no animation of its own: callers change `isFlipping` inside
/// `withAnimation`, as `CoinflipHome` does.
struct MatchCoin: View {
    let result: CoinflipResult?
    var isFlipping = false
    let size: CGFloat

    private var side: CoinflipResult? { isFlipping ? nil : result }

    var body: some View {
        Circle()
            .fill(side?.gradient ?? CoinflipResult.idleGradient)
            .overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: max(1, size / 40)) }
            .overlay {
                if let side {
                    Image(systemName: side.symbolName)
                        .font(.system(size: size / 2, weight: .semibold))
                        .foregroundStyle(.white)
                } else if !isFlipping {
                    Image(systemName: CoinflipResult.idleSymbolName)
                        .font(.system(size: size / 2, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size, height: size)
            .shadow(color: (side?.tint ?? .indigo).opacity(0.5), radius: size / 8)
            .scaleEffect(isFlipping ? 1.2 : 1)
            .accessibilityHidden(true)
    }
}

extension CoinflipResult {
    /// The side's colour, for its glow and score pips: heads orange, tails green.
    var tint: Color {
        switch self {
        case .heads: .orange
        case .tails: .green
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        MatchCoin(result: nil, size: 80)
        MatchCoin(result: .heads, size: 80)
        MatchCoin(result: .tails, size: 80)
        MatchCoin(result: .tails, isFlipping: true, size: 80)
    }
    .padding(40)
}
