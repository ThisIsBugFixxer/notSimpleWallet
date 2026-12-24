import Foundation

/// A plain copy of a recurring rule's values, for rows that can outlive the
/// rule while it is being deleted. See `TransactionSnapshot`.
struct RecurringTransactionSnapshot: Identifiable {
    let id: UUID
    let amount: Decimal
    let date: Date
    let category: SpendingCategory
    let categoryID: UUID?
    let note: String
    let walletID: UUID
    let frequency: Frequency

    init(_ rule: RecurringTransaction) {
        id = rule.id
        amount = rule.amount
        date = rule.date
        category = rule.category
        categoryID = rule.categoryID
        note = rule.note
        walletID = rule.walletID
        frequency = rule.frequency
    }
}
