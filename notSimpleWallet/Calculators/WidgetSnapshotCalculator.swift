import Foundation

/// Builds the widget's figures with the same rules as the dashboard.
enum WidgetSnapshotCalculator {

    static let categoryLimit = 6
    static let recentTransactionLimit = 5

    /// The widget shows the default wallet, or the first one if none is set.
    static func snapshot(
        wallets: [Wallet],
        transactions: [WalletTransaction],
        categories: [TransactionCategory] = [],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WidgetSnapshot? {

        guard let wallet = wallets.first(where: { $0.isDefault }) ?? wallets.first else {
            return nil
        }

        // No summaries: always work from the transactions themselves.
        let figures = DashboardCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            categories: categories,
            budgetSummaries: [],
            now: now,
            calendar: calendar
        )

        guard let range = figures.period?.dateRange(calendar: calendar) else {
            return nil
        }

        return WidgetSnapshot(
            walletID: wallet.id,
            walletName: wallet.name,
            currencyCode: wallet.currencyCode.rawValue,
            budgetAmount: figures.budgetAmount,
            remainingBudget: figures.remainingBudget,
            usedAmount: max(figures.netSpending, 0),
            usedFraction: min(max(figures.usageRatio, 0), 1),
            periodEndExclusive: range.upperBound,
            totalExpenses: figures.totalExpenses,
            categories: split(figures.categoryTotals),
            recentTransactions: figures.recentTransactions
                .prefix(recentTransactionLimit)
                .map { recent(TransactionSnapshot($0), categories: categories) }
        )
    }

    private static func split(_ totals: [CategoryTotal]) -> [WidgetSnapshot.Category] {

        let all = totals.map {
            WidgetSnapshot.Category(
                id: $0.category.id,
                name: $0.category.name,
                colorHex: $0.category.colorHex,
                amount: $0.amount
            )
        }

        guard all.count > categoryLimit else { return all }

        let shown = all.prefix(categoryLimit - 1)
        let rest = all.dropFirst(categoryLimit - 1)
        let combined = WidgetSnapshot.Category(
            // Fixed, so an unchanged snapshot stays equal.
            id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)),
            name: "\(rest.count) more",
            colorHex: "94A3B8",
            amount: rest.reduce(Decimal.zero) { $0 + $1.amount }
        )
        return shown + [combined]
    }

    private static func recent(
        _ transaction: TransactionSnapshot,
        categories: [TransactionCategory]
    ) -> WidgetSnapshot.Transaction {

        let categoryName = DashboardCalculator.categoryName(
            for: transaction,
            categories: categories
        )

        return WidgetSnapshot.Transaction(
            id: transaction.id,
            title: transaction.note.isEmpty ? categoryName : transaction.note,
            categoryName: categoryName,
            amount: transaction.amount,
            date: transaction.date
        )
    }
}
