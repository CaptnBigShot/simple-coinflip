import SwiftUI

/// The compact Messages drawer: a coin that flips and sends at once, and a
/// way to start a match.
struct QuickFlipPanel: View {
    let me: UUID
    let actions: MatchActions

    @State private var reveal = CoinReveal()
    @State private var flipped: CoinflipMatch?
    @State private var unsent: CoinflipMatch?
    @State private var landed = 0

    private var resultText: String {
        guard reveal.isRevealed else { return " " }
        guard let flipped, let side = flipped.winner else { return "Tap to flip" }
        return flipped.resultText(side)
    }

    var body: some View {
        HStack(spacing: 24) {
            VStack(spacing: 12) {
                Button(action: flip) {
                    MatchCoin(result: flipped?.winner, isFlipping: !reveal.isRevealed, size: 100)
                        .padding(8)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("QuickFlipCoin")
                .accessibilityLabel("Flip a coin and send it")
                if let unsent {
                    Button("Not Sent. Try Again") { send(unsent) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("QuickFlipRetry")
                } else {
                    Text(resultText)
                        .font(.headline)
                        .accessibilityIdentifier("QuickFlipResult")
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Flip it together")
                    .font(.title3.bold())
                Text("Ask a question, name the sides, play best of 3 or more.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("New Match", systemImage: "plus") { actions.compose() }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("NewMatchButton")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(.impact(weight: .light), trigger: landed)
    }

    private func flip() {
        guard reveal.isRevealed, unsent == nil else { return }
        // Start the animation before recording the result, so the new result
        // isn't drawn before the coin goes up.
        let flipID = withAnimation(.default) { reveal.flip() }
        let match = CoinflipMatch.quickFlip(by: me)
        flipped = match
        send(match)
        if let flipID {
            Task {
                try? await Task.sleep(for: .seconds(1))
                withAnimation { reveal.land(flipID) }
                landed += 1
            }
        }
    }

    private func send(_ match: CoinflipMatch) {
        unsent = nil
        Task {
            do {
                try await actions.send(match, .quickFlip)
            } catch {
                unsent = match
            }
        }
    }
}

#Preview {
    QuickFlipPanel(me: UUID(), actions: .preview)
        .frame(height: 280)
}
