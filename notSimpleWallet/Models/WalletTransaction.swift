import Foundation
import SwiftData

@Model
final class WalletTransaction {
    var id: UUID
    /// When the user last changed this. Decides which device wins.
    var updatedAt: Date? = nil
    var amount: Decimal
    var date: Date
    // Retained for compatibility with existing records and calculations.
    // Custom categories use categoryID; this enum falls back to Other.
    var category: SpendingCategory
    var categoryID: UUID? = nil
    var note: String
    var walletID: UUID
    var origin: TransactionOrigin
    var recurringTransactionID: UUID?
    var createdAt: Date

    init(
        amount: Decimal,
        date: Date = Date(),
        category: SpendingCategory,
        note: String = "",
        walletID: UUID,
        origin: TransactionOrigin = .manual,
        recurringTransactionID: UUID? = nil,
        categoryID: UUID? = nil
    ) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.category = category
        self.categoryID = categoryID
        self.note = note
        self.walletID = walletID
        self.origin = origin
        self.recurringTransactionID = recurringTransactionID
        self.createdAt = Date()
    }
}
