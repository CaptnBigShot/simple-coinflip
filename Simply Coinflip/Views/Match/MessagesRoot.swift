import SwiftUI

/// Chooses the screen the Messages extension (or the debug harness) shows.
struct MessagesRoot: View {
    let screen: MessagesScreen
    let actions: MatchActions

    var body: some View {
        switch screen.content {
        case .quickFlip:
            QuickFlipPanel(me: screen.me, actions: actions)
        case .composer:
            MatchComposer(participants: screen.participants, actions: actions)
        case .match(let match):
            MatchView(match: match, me: screen.me, actions: actions)
                .id(screen.openCount)
        case .unreadable(.newerVersion):
            ContentUnavailableView(
                "Update Simply Coinflip", systemImage: "arrow.down.app",
                description: Text("This match was sent from a newer version of the app.")
            )
        case .unreadable(.invalid):
            ContentUnavailableView(
                "Can't Open This Match", systemImage: "exclamationmark.triangle",
                description: Text("The message may have been damaged.")
            )
        }
    }
}

#Preview {
    let me = UUID()
    return MessagesRoot(screen: MessagesScreen(content: .quickFlip, me: me, participants: [me]), actions: .preview)
}
