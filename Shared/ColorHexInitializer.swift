import SwiftUI

nonisolated extension Color {
    init(hex: String) {
        let value = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var number: UInt64 = 0
        Scanner(string: value).scanHexInt64(&number)

        let red = Double((number >> 16) & 0xFF) / 255
        let green = Double((number >> 8) & 0xFF) / 255
        let blue = Double(number & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}

nonisolated extension Color {
    /// A category's colour, or gray if its stored hex value is invalid.
    static func category(hex: String) -> Color {
        let digits = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard UInt64(digits, radix: 16) != nil else { return .gray }
        return Color(hex: digits)
    }
}
