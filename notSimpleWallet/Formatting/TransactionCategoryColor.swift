import SwiftUI

extension TransactionCategory {

    /// The category's colour, or gray if its stored hex value is invalid.
    var displayColor: Color {
        let hex = colorHex.trimmingCharacters(
            in: CharacterSet.alphanumerics.inverted
        )

        guard let value = UInt64(hex, radix: 16) else { return .gray }

        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
