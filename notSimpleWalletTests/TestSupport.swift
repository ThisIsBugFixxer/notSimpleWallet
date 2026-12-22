import Foundation
@testable import notSimpleWallet

/// Shared helpers for building test data.
enum TestSupport {

    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    /// Noon UTC, so the date stays on the same day in every time zone.
    static func noon(_ year: Int, _ month: Int, _ day: Int) -> Date {
        utc.date(
            from: DateComponents(year: year, month: month, day: day, hour: 12)
        )!
    }

    static func wallet(
        budget: Decimal = 1000,
        startDay: Int = 1
    ) -> Wallet {
        Wallet(
            name: "Test",
            currencyCode: .gbp,
            budgetAmount: budget,
            periodStartDay: startDay
        )
    }

    static func transaction(
        _ amount: Decimal,
        on date: Date,
        wallet: Wallet,
        categoryID: UUID? = nil,
        category: SpendingCategory = .other
    ) -> WalletTransaction {
        WalletTransaction(
            amount: amount,
            date: date,
            category: category,
            walletID: wallet.id,
            categoryID: categoryID
        )
    }

    static func category(
        _ name: String,
        permanent: Bool = false,
        favourite: Bool = false,
        order: Int = 0
    ) -> TransactionCategory {
        TransactionCategory(
            name: name,
            symbolName: "tag.fill",
            colorHex: "2563EB",
            isPermanent: permanent,
            isFavourite: favourite,
            favouriteOrder: order
        )
    }
}
