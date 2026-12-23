import Foundation

/// Total spent in one category during a period.
struct CategoryTotal: Identifiable {
    let category: TransactionCategory
    let amount: Decimal

    var id: UUID { category.id }

    var doubleAmount: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
}
