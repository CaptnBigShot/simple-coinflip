#if DEBUG
import SwiftUI

/// A stand-in for Messages, so UI tests can drive the match screens in the
/// app: two people's phones side by side, sharing one chat.
///
/// Each phone shows the chat, the app drawer or the expanded app, as
/// Messages does. A message sent from one phone appears in the chat on both,
/// every flip of a match replaces that match's bubble, and a phone with the
/// same match open is handed the new flip, as `MessagesViewController` is.
struct MatchHarness: View {
    /// One person's phone.
    struct Phone {
        enum Mode: Equatable {
            /// Just the conversation.
            case chat
            /// The conversation with the app drawer open.
            case drawer
            /// The app taking up the screen.
            case expanded(MessagesScreen.Content)
        }

        let name: String
        let id: UUID
        var mode: Mode
        /// The session of the match open on this phone: its flips go into it.
        var session: Int?
        var openCount = 0
    }

    /// A message in the chat. `session` is nil for a quick flip.
    struct Bubble: Identifiable {
        let id: Int
        let session: Int?
        let match: CoinflipMatch
        let sender: UUID
    }

    private static let phoneSize = CGSize(width: 390, height: 760)

    @State private var phones = [
        Phone(name: "You", id: UUID(uuidString: "00000000-0000-0000-0000-00000000000A") ?? UUID(), mode: .drawer),
        Phone(name: "Alex", id: UUID(uuidString: "00000000-0000-0000-0000-00000000000B") ?? UUID(), mode: .chat),
    ]
    @State private var chat: [Bubble] = []
    @State private var lastID = 0
    @State private var sentCount = 0
    @State private var failNextSend = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geometry in
                // Side by side where they fit (iPad); one above the other on iPhone.
                let sideBySide = geometry.size.width >= 2 * 340 + 36
                let width = sideBySide ? min(Self.phoneSize.width, (geometry.size.width - 36) / 2) : geometry.size.width - 24
                let height = sideBySide ? min(Self.phoneSize.height, geometry.size.height - 24) : (geometry.size.height - 36) / 2
                let layout = sideBySide ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 12))
                layout {
                    ForEach(phones.indices, id: \.self) { index in
                        phone(index, width: width)
                            .frame(width: width, height: height)
                            .background(Color(.systemBackground))
                            .clipShape(.rect(cornerRadius: 24))
                            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.quaternary, lineWidth: 2) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(.secondarySystemBackground))
        }
        .ignoresSafeArea(.keyboard)
    }

    // MARK: Phones

    private func phone(_ index: Int, width: CGFloat) -> some View {
        let phone = phones[index]
        return VStack(spacing: 0) {
            Text(phone.name)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(.bar)
            switch phone.mode {
            case .chat:
                transcript(for: index, width: width)
                Button { phones[index].mode = .drawer } label: {
                    Label("Simply Coinflip", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .padding(8)
                .accessibilityIdentifier("HarnessOpenDrawer")
            case .drawer:
                transcript(for: index, width: width)
                VStack(spacing: 0) {
                    closeButton(systemImage: "xmark", id: "HarnessClose") { phones[index].mode = .chat }
                    MessagesRoot(screen: screen(for: index, content: .quickFlip), actions: actions(for: index))
                }
                .frame(height: 200)
                .background(Color(.secondarySystemBackground))
            case .expanded(let content):
                closeButton(systemImage: "chevron.down", id: "HarnessCollapse") { phones[index].mode = .drawer }
                MessagesRoot(screen: screen(for: index, content: content), actions: actions(for: index))
                    .frame(maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Phone-\(phone.name)")
    }

    private func closeButton(systemImage: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .foregroundStyle(.secondary)
        .accessibilityLabel("Close")
        .accessibilityIdentifier(id)
    }

    /// The chat, newest at the bottom. Tapping a bubble opens it, as in Messages.
    private func transcript(for index: Int, width: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(chat) { bubble in
                    let isMine = bubble.sender == phones[index].id
                    Button { open(bubble, on: index) } label: { BubbleView(match: bubble.match, width: min(200, width * 0.75)) }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
                        .accessibilityLabel(bubble.match.accessibilityText)
                        .accessibilityIdentifier("ChatBubble")
                }
            }
            .padding(10)
        }
        .defaultScrollAnchor(.bottom)
        .frame(maxHeight: .infinity)
    }

    private func screen(for index: Int, content: MessagesScreen.Content) -> MessagesScreen {
        let me = phones[index].id
        return MessagesScreen(
            content: content, me: me,
            participants: [me] + phones.map(\.id).filter { $0 != me },
            openCount: phones[index].openCount
        )
    }

    // MARK: Messages

    private func open(_ bubble: Bubble, on index: Int) {
        let showing: MessagesScreen.Content = if case .expanded(let content) = phones[index].mode { content } else { .composer }
        let opening = MessagesScreen.Content.opening(
            .success(bubble.match),
            isOpenSession: bubble.session != nil && bubble.session == phones[index].session,
            showing: showing
        )
        phones[index].session = bubble.session
        if opening.startsAfresh { phones[index].openCount += 1 }
        phones[index].mode = .expanded(opening.content)
    }

    private func actions(for index: Int) -> MatchActions {
        MatchActions(
            send: { match, kind in try send(match, kind, from: index) },
            compose: { phones[index].mode = .expanded(.composer) },
            close: { phones[index].mode = .drawer }
        )
    }

    private func send(_ match: CoinflipMatch, _ kind: MatchSendKind, from index: Int) throws {
        if failNextSend {
            failNextSend = false
            throw HarnessError.sendFailed
        }
        let session: Int? = switch kind {
        case .quickFlip: nil
        case .newMatch, .rematch: newID()
        case .update: phones[index].session ?? newID()
        }
        if let session {
            chat.removeAll { $0.session == session }
        }
        chat.append(Bubble(id: newID(), session: session, match: match, sender: phones[index].id))
        sentCount += 1

        switch kind {
        case .quickFlip:
            break
        case .newMatch:
            phones[index].mode = .chat
        case .rematch:
            phones[index].session = session
            phones[index].openCount += 1
            phones[index].mode = .expanded(.match(match))
        case .update:
            // As on an iPhone, Messages then selects the bubble just sent.
            if let bubble = chat.last { open(bubble, on: index) }
        }

        // Anyone else with this match open gets the new flip.
        for other in phones.indices where other != index && session != nil && phones[other].session == session {
            if case .expanded(.match) = phones[other].mode {
                phones[other].mode = .expanded(.match(match))
            }
        }
    }

    private func newID() -> Int {
        lastID += 1
        return lastID
    }

    // MARK: Controls

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(chat.last?.match.caption ?? "No messages")
                    .font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("HarnessLastCaption")
                if let subcaption = chat.last?.match.subcaption {
                    Text(subcaption)
                        .font(.caption)
                        .accessibilityIdentifier("HarnessLastSubcaption")
                }
            }
            Spacer()
            Text("\(sentCount) sent")
                .font(.caption)
                .accessibilityIdentifier("HarnessSentCount")
            Toggle("Fail Next Send", isOn: $failNextSend)
                .labelsHidden()
                .accessibilityLabel("Fail Next Send")
                .accessibilityIdentifier("HarnessFailNextSend")
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private enum HarnessError: Error { case sendFailed }
}

/// A match bubble as Messages draws it: the picture above its captions.
private struct BubbleView: View {
    let match: CoinflipMatch
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MatchCard(match: match)
                .scaleEffect(width / MatchCard.size.width)
                .frame(width: width, height: width * MatchCard.size.height / MatchCard.size.width)
            VStack(alignment: .leading, spacing: 2) {
                Text(match.caption)
                    .font(.footnote.weight(.semibold))
                if let subcaption = match.subcaption {
                    Text(subcaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .frame(width: width, alignment: .leading)
            .background(Color(.systemGray5))
        }
        .clipShape(.rect(cornerRadius: 14))
    }
}

#Preview {
    MatchHarness()
}
#endif
