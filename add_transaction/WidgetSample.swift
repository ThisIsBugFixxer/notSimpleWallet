import Foundation

extension WidgetSnapshot {
    /// Example figures for previews and the widget gallery.
    static var sample: WidgetSnapshot {
        WidgetSnapshot(
            walletID: UUID(),
            walletName: "Everyday",
            currencyCode: "GBP",
            budgetAmount: 1000,
            remainingBudget: 420,
            usedAmount: 580,
            usedFraction: 0.58,
            periodEndExclusive: .distantFuture,
            totalExpenses: 580,
            categories: [
                Category(id: UUID(), name: "Bills", colorHex: "16A34A", amount: 260),
                Category(id: UUID(), name: "Food", colorHex: "F97316", amount: 190),
                Category(id: UUID(), name: "Transport", colorHex: "0EA5E9", amount: 130)
            ],
            recentTransactions: [
                Transaction(id: UUID(), title: "Groceries", categoryName: "Food", amount: -42, date: .now),
                Transaction(id: UUID(), title: "Train", categoryName: "Transport", amount: -18, date: .now),
                Transaction(id: UUID(), title: "Refund", categoryName: "Other", amount: 25, date: .now)
            ]
        )
    }
}
