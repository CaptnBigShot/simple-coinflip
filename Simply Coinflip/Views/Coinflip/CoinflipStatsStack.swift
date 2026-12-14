import SwiftUI

/// The row across the top: heads tally, the result, tails tally.
/// The tallies only appear once there's more than one flip to compare.
///
struct CoinflipStatsStack: View {
    let result: CoinflipResult?
    let headsCount: Int
    let tailsCount: Int
    let isRevealed: Bool
    let layout: CoinflipLayout

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isRevealed {
                Spacer()
                tally(.heads, count: headsCount, identifier: "TotalHeadsCount")
                resultText
                    .frame(maxWidth: .infinity)
                    .padding(layout.statsPadding)
                tally(.tails, count: tailsCount, identifier: "TotalTailsCount")
                Spacer()
            }
        }
        .font(layout.statsFont)
        .scaledToFit()
        .minimumScaleFactor(0.01)
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var resultText: some View {
        // A blank (not empty) string keeps the row's height when there's no result.
        Group {
            if let result {
                Text("It's \(result.title)!")
            } else {
                Text(verbatim: " ")
            }
        }
        .accessibilityIdentifier("CoinflipResult")
    }

    private func tally(_ side: CoinflipResult, count: Int, identifier: String) -> some View {
        VStack {
            if headsCount + tailsCount > 1 {
                Image(systemName: side.symbolName)
                    .imageScale(.small)
                    .accessibilityLabel(side.title)
                    .accessibilityIdentifier("\(identifier)Icon")
                Text(count.description)
                    .accessibilityIdentifier(identifier)
            }
        }
        .padding(layout.statsPadding)
    }
}

#Preview {
    CoinflipStatsStack(result: .heads, headsCount: 1, tailsCount: 2, isRevealed: true, layout: .compact)
        .background(.black)
        .foregroundStyle(.white)
}
