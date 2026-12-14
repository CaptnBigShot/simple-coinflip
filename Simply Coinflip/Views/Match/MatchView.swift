import SwiftUI

/// The expanded screen for an open match: the score, the rounds so far and
/// the controls to call, flip, skip a turn or start a rematch.
struct MatchView: View {
    let match: CoinflipMatch
    let me: UUID
    let actions: MatchActions

    /// A message that failed to send, kept so it can be sent again unchanged.
    private struct Unsent {
        var match: CoinflipMatch
        var kind: MatchSendKind
    }

    @State private var current: CoinflipMatch
    @State private var reveal = CoinReveal()
    @State private var call: CoinflipResult?
    @State private var isSending = false
    @State private var unsent: Unsent?
    @State private var landed = 0

    init(match: CoinflipMatch, me: UUID, actions: MatchActions) {
        self.match = match
        self.me = me
        self.actions = actions
        _current = State(initialValue: match)
    }

    private var myIndex: Int? { current.index(of: me) }
    private var needsCall: Bool { current.callsIt && current.canFlip(as: myIndex) }
    private var shown: CoinflipResult? { current.winner ?? current.rounds.last?.result }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if !current.title.isEmpty {
                    Text(current.title)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("MatchTitle")
                }
                scoreboard
                status
                rounds
                controls
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .onChange(of: match) { _, newMatch in
            current = newMatch
            call = nil
        }
        .sensoryFeedback(.impact(weight: .light), trigger: landed)
    }

    // MARK: Pieces

    private var scoreboard: some View {
        HStack(alignment: .top) {
            side(.heads, id: "MatchHeadsScore")
            MatchCoin(result: shown, isFlipping: !reveal.isRevealed, size: 120)
                .padding(.top, 24)
            side(.tails, id: "MatchTailsScore")
        }
    }

    private func side(_ side: CoinflipResult, id: String) -> some View {
        let isLoser = current.winner.map { $0 != side } ?? false
        return VStack(spacing: 6) {
            MatchCoin(result: side, size: 36)
            Text(current.name(of: side))
                .font(.headline)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if current.bestOf >= 3 {
                Text("\(current.wins(side))")
                    .font(.system(size: 44, weight: .bold).monospacedDigit())
                    .accessibilityIdentifier(id)
            }
        }
        .frame(maxWidth: .infinity)
        .opacity(isLoser ? 0.4 : 1)
    }

    private var status: some View {
        VStack(spacing: 4) {
            Text(statusText)
                .font(.title3.weight(.semibold))
                .accessibilityIdentifier("MatchStatus")
            if let hint {
                Text(hint)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// Before the first flip, the rules; after it, the match's status.
    private var statusText: String {
        if !reveal.isRevealed { return "Flipping…" }
        guard current.rounds.isEmpty else { return current.statusText }
        return current.bestOf == 1 ? "One flip decides it" : "Best of \(current.bestOf) · first to \(current.winsNeeded)"
    }

    /// Why this person can't flip, if they can't.
    private var hint: String? {
        if current.isOver { return nil }
        switch current.flipper {
        case .turns where !current.canFlip(as: myIndex):
            return "Waiting for the next person to flip"
        case .starter where myIndex != 0:
            return "Only the person who started this match can flip"
        default:
            return nil
        }
    }

    @ViewBuilder
    private var rounds: some View {
        if !current.rounds.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(current.rounds.enumerated()), id: \.offset) { index, round in
                        chip(round, number: index + 1)
                    }
                }
                .padding(.horizontal)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func chip(_ round: CoinflipMatch.Round, number: Int) -> some View {
        HStack(spacing: 4) {
            Text("\(number) · \(current.name(of: round.result))" + (round.flipper == myIndex && myIndex != nil ? " · You" : ""))
            if let calledIt = round.calledIt {
                Image(systemName: calledIt ? "checkmark" : "xmark")
            }
        }
        .font(.footnote.weight(.medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.quaternary, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("MatchRound\(number)")
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: 12) {
            if let unsent {
                Button { send(unsent.match, unsent.kind) } label: {
                    Text("Not Sent. Try Again").frame(maxWidth: .infinity)
                }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("MatchRetry")
            } else if current.isOver {
                Button { send(current.rematch(), .rematch) } label: {
                    Label("Rematch", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSending)
                .accessibilityIdentifier("MatchRematchButton")
            } else {
                if needsCall {
                    Picker("Call It", selection: $call) {
                        ForEach(CoinflipResult.allCases, id: \.self) { side in
                            Text(current.name(of: side)).tag(CoinflipResult?.some(side))
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("MatchCall")
                }
                Button(action: flip) {
                    Text(flipTitle).frame(maxWidth: .infinity)
                }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canFlipNow)
                    .accessibilityIdentifier("MatchFlipButton")
                if current.canSkipTurn && current.nextFlipper != myIndex {
                    Button(action: skipTurn) {
                        Text("Skip Their Turn").frame(maxWidth: .infinity)
                    }
                        .buttonStyle(.bordered)
                        .disabled(isSending)
                        .accessibilityIdentifier("MatchSkipButton")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .controlSize(.large)
    }

    private var canFlipNow: Bool {
        reveal.isRevealed && !isSending && current.canFlip(as: myIndex) && (!current.callsIt || call != nil)
    }

    private var flipTitle: String {
        if !current.canFlip(as: myIndex) { return "Not Your Turn" }
        if current.callsIt && call == nil { return "Call a Side First" }
        return "Flip"
    }

    // MARK: Actions

    private func flip() {
        guard reveal.isRevealed, !isSending, current.canFlip(as: myIndex), !current.callsIt || call != nil else { return }
        // Start the animation before recording the result, so the new result
        // isn't drawn before the coin goes up.
        let flipID = withAnimation(.default) { reveal.flip() }
        var next = current
        next.flip(as: myIndex, call: call)
        current = next
        call = nil
        send(next, .update)
        if let flipID {
            Task {
                try? await Task.sleep(for: .seconds(1))
                withAnimation { reveal.land(flipID) }
                landed += 1
            }
        }
    }

    private func skipTurn() {
        var next = current
        next.skipTurn()
        current = next
        send(next, .update)
    }

    private func send(_ match: CoinflipMatch, _ kind: MatchSendKind) {
        isSending = true
        unsent = nil
        Task {
            do {
                try await actions.send(match, kind)
            } catch {
                unsent = Unsent(match: match, kind: kind)
            }
            isSending = false
        }
    }
}

#Preview("Mid-match") {
    let people = [UUID(), UUID()]
    var match = CoinflipMatch(
        title: "What should we eat for dinner?", headsName: "Burgers", tailsName: "Shawarma",
        bestOf: 3, flipper: .turns, callsIt: true, participants: people
    )
    match.flip(as: 1, call: .heads, result: .heads)
    return MatchView(match: match, me: people[0], actions: .preview)
}

#Preview("Finished") {
    let people = [UUID()]
    var match = CoinflipMatch(bestOf: 3, participants: people)
    match.flip(as: 0, result: .tails)
    match.flip(as: 0, result: .tails)
    return MatchView(match: match, me: people[0], actions: .preview)
}
