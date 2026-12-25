import Foundation
import SwiftData

@Model
final class RecurringTransaction {
    var id: UUID
    /// When the user last changed this. Decides which device wins.
    var updatedAt: Date? = nil
    var amount: Decimal
    var date: Date
    // Legacy enum retained so existing records remain readable.
    var category: SpendingCategory
    var categoryID: UUID? = nil
    var note: String
    var walletID: UUID
    var frequency: Frequency
    var createdAt: Date
    var lastGeneratedDate: Date? = nil

    init(
        amount: Decimal,
        date: Date,
        category: SpendingCategory,
        note: String = "",
        walletID: UUID,
        frequency: Frequency,
        categoryID: UUID? = nil
    ) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.category = category
        self.categoryID = categoryID
        self.note = note
        self.walletID = walletID
        self.frequency = frequency
        self.createdAt = Date()
    }
}
