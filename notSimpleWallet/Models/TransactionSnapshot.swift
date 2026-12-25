import Foundation

/// A plain copy of a transaction's values.
///
/// Views that can outlive a deleted transaction (list rows during the delete
/// animation, sheets) must hold this instead of the SwiftData model, because
/// reading a deleted model object crashes.
struct TransactionSnapshot: Identifiable {
    let id: UUID
    let amount: Decimal
    let date: Date
    let category: SpendingCategory
    let categoryID: UUID?
    let note: String
    let walletID: UUID
    let origin: TransactionOrigin
    let createdAt: Date

    init(_ transaction: WalletTransaction) {
        id = transaction.id
        amount = transaction.amount
        date = transaction.date
        category = transaction.category
        categoryID = transaction.categoryID
        note = transaction.note
        walletID = transaction.walletID
        origin = transaction.origin
        createdAt = transaction.createdAt
    }
}
