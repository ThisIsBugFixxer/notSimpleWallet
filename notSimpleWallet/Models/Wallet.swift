import Foundation
import SwiftData

@Model
final class Wallet {

    var id: UUID
    /// When the user last changed this. Decides which device wins.
    var updatedAt: Date? = nil

    var name: String
    var currencyCode: Currency

    var budgetAmount: Decimal

    var periodStartDay: Int

    var isDefault: Bool
    
    var createdAt: Date

    init(
        name: String,
        currencyCode: Currency = .gbp,
        budgetAmount: Decimal = 0,
        periodStartDay: Int = 1,
        isDefault: Bool = false
    ) {
        self.id = UUID()
        self.name = name
        self.currencyCode = currencyCode
        self.budgetAmount = budgetAmount
        self.periodStartDay = periodStartDay
        self.isDefault = isDefault
        self.createdAt = Date()
    }
}

