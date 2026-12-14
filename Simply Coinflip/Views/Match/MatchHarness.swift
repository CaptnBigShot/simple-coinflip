#if DEBUG
import SwiftUI

/// A stand-in for Messages, so UI tests can drive the match screens in the
/// app. It keeps a fake chat of sent matches and lets the tester choose
/// which of three people is looking.
struct MatchHarness: View {
    private static let people: [(id: UUID, label: String)] = [
        (UUID(uuidString: "00000000-0000-0000-0000-00000000000A") ?? UUID(), "You"),
        (UUID(uuidString: "00000000-0000-0000-0000-00000000000B") ?? UUID(), "Alex"),
        (UUID(uuidString: "00000000-0000-0000-0000-00000000000C") ?? UUID(), "Sam"),
    ]

    @State private var viewer = 0
    @State private var content = MessagesScreen.Content.quickFlip
    @State private var openCount = 0
    @State private var sent: [CoinflipMatch] = []
    @State private var failNextSend = false

    private var screen: MessagesScreen {
        let ids = Self.people.map(\.id)
        let me = ids[viewer]
        return MessagesScreen(
            content: content, me: me,
            participants: [me] + ids.filter { $0 != me },
            openCount: openCount
        )
    }

    private var actions: MatchActions {
        MatchActions(
            send: { match, kind in
                if failNextSend {
                    failNextSend = false
                    throw HarnessError.sendFailed
                }
                sent.append(match)
                switch kind {
                case .quickFlip: break
                case .newMatch: content = .quickFlip
                case .rematch:
                    content = .match(match)
                    openCount += 1
                case .update: content = .match(match)
                }
            },
            compose: { content = .composer },
            close: { content = .quickFlip }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            MessagesRoot(screen: screen, actions: actions)
        }
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Viewing As", selection: $viewer) {
                ForEach(Self.people.indices, id: \.self) { Text(Self.people[$0].label).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("HarnessViewer")
            HStack {
                if let last = sent.last {
                    // The bubble's picture, at bubble size.
                    MatchCard(match: last)
                        .scaleEffect(0.4)
                        .frame(width: MatchCard.size.width * 0.4, height: MatchCard.size.height * 0.4)
                        .clipShape(.rect(cornerRadius: 8))
                }
                VStack(alignment: .leading) {
                    Text(sent.last?.caption ?? "No messages")
                        .font(.footnote.weight(.semibold))
                        .accessibilityIdentifier("HarnessLastCaption")
                    if let subcaption = sent.last?.subcaption {
                        Text(subcaption)
                            .font(.caption)
                            .accessibilityIdentifier("HarnessLastSubcaption")
                    }
                }
                Spacer()
                Text("\(sent.count) sent")
                    .font(.caption)
                    .accessibilityIdentifier("HarnessSentCount")
            }
            HStack {
                Button("Open Last") {
                    guard let last = sent.last else { return }
                    content = .match(last)
                    openCount += 1
                }
                .accessibilityIdentifier("HarnessOpenBubble")
                Button("Drawer") { content = .quickFlip }
                    .accessibilityIdentifier("HarnessClose")
                Toggle("Fail Next Send", isOn: $failNextSend)
                    .accessibilityIdentifier("HarnessFailNextSend")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .font(.footnote)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private enum HarnessError: Error { case sendFailed }
}

#Preview {
    MatchHarness()
}
#endif
