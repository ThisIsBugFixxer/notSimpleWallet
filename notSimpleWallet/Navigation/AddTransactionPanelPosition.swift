import SwiftUI

/// Where the Add Transaction panel sits on wide iOS layouts.
enum AddTransactionPanelPosition: String {
    case right
    case left
    case centre

    var alignment: Alignment {
        switch self {
        case .right: .trailing
        case .left: .leading
        case .centre: .center
        }
    }
}
