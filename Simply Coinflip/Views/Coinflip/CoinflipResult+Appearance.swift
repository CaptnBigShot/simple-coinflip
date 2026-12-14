import SwiftUI

extension CoinflipResult {
    var title: String {
        switch self {
        case .heads: "Heads"
        case .tails: "Tails"
        }
    }

    /// Heads is a head; tails is a cat (it has one).
    var symbolName: String {
        switch self {
        case .heads: "brain.head.profile"
        case .tails: "cat"
        }
    }

    var gradient: LinearGradient {
        switch self {
        case .heads: .vertical(.yellow, .orange)
        case .tails: .vertical(.mint, .green)
        }
    }

    /// Shown before the first flip.
    static let idleSymbolName = "centsign.circle"

    /// Used before the first flip and while the coin is in the air.
    static var idleGradient: LinearGradient { .vertical(.teal, .indigo) }
}

private extension LinearGradient {
    static func vertical(_ top: Color, _ bottom: Color) -> LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }
}
