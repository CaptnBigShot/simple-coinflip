import Messages
import SwiftUI

/// Turns a match into a Messages bubble, and a bubble back into a match.
@MainActor
enum MatchMessage {
    /// A message for `match`. Messages in the same `session` replace each
    /// other in the transcript, so a match shows as one bubble.
    static func make(_ match: CoinflipMatch, session: MSSession?) -> MSMessage {
        let message = session.map(MSMessage.init(session:)) ?? MSMessage()
        let layout = MSMessageTemplateLayout()
        layout.image = image(of: match)
        layout.caption = match.caption
        layout.subcaption = match.subcaption
        layout.trailingCaption = match.bestOfText
        message.layout = layout
        message.url = match.link
        message.summaryText = match.summaryText
        message.accessibilityLabel = match.accessibilityText
        return message
    }

    static func match(in message: MSMessage) -> Result<CoinflipMatch, MatchLinkError> {
        guard let url = message.url else { return .failure(.invalid) }
        return Result { () throws(MatchLinkError) in try CoinflipMatch(link: url) }
    }

    /// The bubble's picture. People without the extension see only this and
    /// the captions.
    private static func image(of match: CoinflipMatch) -> UIImage? {
        let renderer = ImageRenderer(content: MatchCard(match: match))
        renderer.scale = 3
        return renderer.uiImage
    }
}
