import Foundation
import SwiftData

@Model
final class TransactionCategory {
    var id: UUID
    /// When the user last changed this. Decides which device wins.
    var updatedAt: Date? = nil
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
