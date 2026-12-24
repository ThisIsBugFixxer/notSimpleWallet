import SwiftUI

extension TransactionCategory {

    /// The category's colour, or gray if its stored hex value is invalid.
    var displayColor: Color {
        Color.category(hex: colorHex)
    }
}
