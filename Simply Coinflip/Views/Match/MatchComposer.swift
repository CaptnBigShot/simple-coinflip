import SwiftUI

/// The form for a new match: question, side names, length and rules.
struct MatchComposer: View {
    let participants: [UUID]
    let actions: MatchActions

    @State private var title = ""
    @State private var headsName = ""
    @State private var tailsName = ""
    @State private var bestOf = 3
    @State private var flipper = CoinflipMatch.Flipper.anyone
    @State private var callsIt = false
    @State private var isSending = false
    @State private var showsError = false
    @FocusState private var titleFocused: Bool
    @FocusState private var focusedSide: CoinflipResult?

    private var flipperFooter: String {
        switch flipper {
        case .anyone: "Whoever taps first flips the next round."
        case .turns: "Everyone takes a turn, and you go last. Anyone can skip someone who's away."
        case .starter: "Only you can flip. Everyone else follows the score."
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Question", text: $title, prompt: Text("What should we eat for dinner?"), axis: .vertical)
                        .lineLimit(1...3)
                        .focused($titleFocused)
                        .accessibilityIdentifier("ComposerTitle")
                }
                Section("Sides") {
                    sideRow(.heads, name: $headsName, id: "ComposerHeads")
                    sideRow(.tails, name: $tailsName, id: "ComposerTails")
                }
                Section {
                    Stepper(value: $bestOf, in: CoinflipMatch.bestOfRange, step: 2) {
                        Text("Best of \(bestOf)")
                    }
                    .accessibilityIdentifier("ComposerBestOf")
                } footer: {
                    Text(bestOf == 1 ? "One flip decides it." : "First to \(bestOf / 2 + 1) wins.")
                }
                Section {
                    Picker("Who Flips", selection: $flipper) {
                        Text("Anyone").tag(CoinflipMatch.Flipper.anyone)
                        Text("Take Turns").tag(CoinflipMatch.Flipper.turns)
                        Text("Only Me").tag(CoinflipMatch.Flipper.starter)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("ComposerFlipper")
                    Toggle("Call It Before Each Flip", isOn: $callsIt)
                        .accessibilityIdentifier("ComposerCallsIt")
                } footer: {
                    Text(flipperFooter)
                }
            }
            .navigationTitle("New Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { actions.close() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", action: send)
                        .disabled(isSending)
                        .accessibilityIdentifier("ComposerSend")
                }
            }
            .alert("Couldn't Send the Match", isPresented: $showsError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Check your connection and try again.")
            }
        }
        .onAppear { titleFocused = true }
    }

    private func sideRow(_ side: CoinflipResult, name: Binding<String>, id: String) -> some View {
        HStack(spacing: 12) {
            MatchCoin(result: side, size: 26)
            TextField(side.title, text: name, prompt: Text(side.title))
                .focused($focusedSide, equals: side)
                // Return in Heads goes on to Tails.
                .submitLabel(side == .heads ? .next : .done)
                .onSubmit { if side == .heads { focusedSide = .tails } }
                .accessibilityIdentifier(id)
        }
    }

    private func send() {
        let match = CoinflipMatch(
            title: title, headsName: headsName, tailsName: tailsName,
            bestOf: bestOf, flipper: flipper, callsIt: callsIt, participants: participants
        )
        isSending = true
        Task {
            do {
                try await actions.send(match, .newMatch)
            } catch {
                showsError = true
            }
            isSending = false
        }
    }
}

#Preview {
    MatchComposer(participants: [UUID()], actions: .preview)
}
