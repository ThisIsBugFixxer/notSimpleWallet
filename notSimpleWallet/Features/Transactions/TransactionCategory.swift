import Foundation
import SwiftData
import SwiftUI

@Model
final class TransactionCategory {
    var id: UUID
    var name: String
    var symbolName: String
    var colorHex: String
    var isPermanent: Bool
    var isFavourite: Bool
    var favouriteOrder: Int

    init(
        id: UUID = UUID(),
        name: String,
        symbolName: String,
        colorHex: String,
        isPermanent: Bool = false,
        isFavourite: Bool = false,
        favouriteOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.isPermanent = isPermanent
        self.isFavourite = isFavourite
        self.favouriteOrder = favouriteOrder
    }
}

extension SpendingCategory {
    static func legacyValue(for categoryName: String) -> SpendingCategory {
        allCases.first {
            $0.rawValue.caseInsensitiveCompare(categoryName) == .orderedSame
        } ?? .other
    }
}

extension Color {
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
