import SwiftUI

/// The picture in a match's message bubble.
///
/// It is rendered once with `ImageRenderer`, so it uses fixed sizes, an explicit
/// dark background, no materials and no animation. The question and the score
/// are the bubble's captions, so the card doesn't draw them.
struct MatchCard: View {
    let match: CoinflipMatch

    static let size = CGSize(width: 300, height: 200)

    private var shown: CoinflipResult? { match.winner ?? match.rounds.last?.result }

    var body: some View {
        content
            .frame(width: Self.size.width, height: Self.size.height)
            .background {
                ZStack {
                    Color.black
                    RadialGradient(
                        colors: [.white.opacity(0.14), .clear],
                        center: .center, startRadius: 0, endRadius: 190
                    )
                }
            }
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        if match.title.isEmpty && match.bestOf == 1 {
            MatchCoin(result: shown, size: 110)
        } else {
            HStack(spacing: 0) {
                column(for: .heads)
                MatchCoin(result: shown, size: 96)
                column(for: .tails)
            }
        }
    }

    private func column(for side: CoinflipResult) -> some View {
        let isLoser = match.winner.map { $0 != side } ?? false
        return VStack(spacing: 6) {
            MatchCoin(result: side, size: 30)
            Text(match.name(of: side))
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
            if match.bestOf >= 3 {
                Text("\(match.wins(side))")
                    .font(.system(size: 28, weight: .bold).monospacedDigit())
                if match.winsNeeded <= 5 {
                    pips(for: side)
                }
            }
        }
        .frame(width: 80)
        .opacity(isLoser ? 0.4 : 1)
    }

    private func pips(for side: CoinflipResult) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<match.winsNeeded, id: \.self) { index in
                Circle()
                    .fill(index < match.wins(side) ? side.tint : .white.opacity(0.2))
                    .frame(width: 8, height: 8)
            }
        }
    }
}
#Preview {
    var match = CoinflipMatch(title: "Dinner", headsName: "Burgers", tailsName: "Shawarma", bestOf: 5, participants: [UUID()])
    match.flip(as: 0, result: .heads)
    match.flip(as: 0, result: .tails)
    match.flip(as: 0, result: .heads)
    return MatchCard(match: match)
}
