import Messages
import os
import SwiftUI
import UIKit

/// The Messages extension's entry point. It works out which screen to show
/// from the conversation, hands it to SwiftUI as a plain value, and sends
/// the messages the screens ask for.
final class MessagesViewController: MSMessagesAppViewController {
    /// What the expanded view shows; the compact view always shows the
    /// quick-flip drawer.
    private var expanded: MessagesScreen.Content = .composer
    /// Counts the matches opened, so a newly opened one starts afresh.
    private var openCount = 0
    /// The open match's session: its next flips go into it, so Messages
    /// replaces its bubble rather than adding another.
    private var session: MSSession?
    /// Stands in for the local participant if there is no conversation.
    private let fallbackID = UUID()
    private lazy var host = UIHostingController(rootView: root)
    /// Messages' calls into the extension, for Console when a device does
    /// something the Simulator doesn't.
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Simply Coinflip", category: "Messages")

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
    }

    // MARK: Messages

    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        log.info("willBecomeActive, selected message: \(conversation.selectedMessage != nil)")
        if let message = conversation.selectedMessage {
            open(message)
        } else {
            expanded = .composer
            session = nil
        }
        render()
    }

    override func didSelect(_ message: MSMessage, conversation: MSConversation) {
        super.didSelect(message, conversation: conversation)
        log.info("didSelect")
        open(message)
        render()
    }

    /// Shows a flip someone else just made in the match that's open.
    override func didReceive(_ message: MSMessage, conversation: MSConversation) {
        super.didReceive(message, conversation: conversation)
        log.info("didReceive")
        guard let session, message.session == session, case .match = expanded,
              case .success(let match) = MatchMessage.match(in: message)
        else { return }
        expanded = .match(match)
        render()
    }

    override func didTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        super.didTransition(to: presentationStyle)
        log.info("didTransition to \(presentationStyle.rawValue)")
        render()
    }

    // MARK: Screens

    private func open(_ message: MSMessage) {
        let isOpenSession = session != nil && message.session == session
        let opening = MessagesScreen.Content.opening(
            MatchMessage.match(in: message), isOpenSession: isOpenSession, showing: expanded
        )
        log.info("open, starts afresh: \(opening.startsAfresh)")
        session = message.session
        expanded = opening.content
        if opening.startsAfresh { openCount += 1 }
    }

    private func render() {
        host.rootView = root
    }

    private var root: MessagesRoot {
        MessagesRoot(screen: screen, actions: MatchActions(
            send: { [weak self] match, kind in try await self?.send(match, kind) },
            compose: { [weak self] in self?.compose() },
            close: { [weak self] in self?.close() }
        ))
    }

    private var screen: MessagesScreen {
        let me = activeConversation?.localParticipantIdentifier ?? fallbackID
        // Sorted, so every device lists the others in the same order.
        let others = (activeConversation?.remoteParticipantIdentifiers ?? [])
            .sorted { $0.uuidString < $1.uuidString }
        return MessagesScreen(
            content: presentationStyle == .compact ? .quickFlip : expanded,
            me: me,
            participants: [me] + others,
            openCount: openCount
        )
    }

    // MARK: Actions

    private func compose() {
        expanded = .composer
        render()
        requestPresentationStyle(.expanded)
    }

    private func close() {
        expanded = .composer
        requestPresentationStyle(.compact)
    }

    /// Sends the message at once, rather than putting it in the input field,
    /// so a result can't be quietly flipped again before anyone sees it.
    private func send(_ match: CoinflipMatch, _ kind: MatchSendKind) async throws {
        guard let conversation = activeConversation else { throw SendError.noConversation }
        let session: MSSession? = switch kind {
        case .quickFlip: nil
        case .newMatch, .rematch: MSSession()
        case .update: self.session ?? MSSession()
        }
        let message = MatchMessage.make(match, session: session)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            // Messages may call back on any queue, so this mustn't be main-actor isolated.
            conversation.send(message) { @Sendable error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }

        switch kind {
        case .quickFlip:
            break
        case .newMatch:
            dismiss()
        case .rematch:
            self.session = session
            openCount += 1
            expanded = .match(match)
            render()
        case .update:
            self.session = session
            expanded = .match(match)
            render()
        }
    }

    private enum SendError: Error {
        case noConversation
    }
}
