import Foundation

/// Builds the widget's figures with the same rules as the dashboard.
enum WidgetSnapshotCalculator {

    /// The widget shows the default wallet, or the first one if none is set.
    static func snapshot(
        wallets: [Wallet],
        transactions: [WalletTransaction],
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
            categories: [],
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
            periodEndExclusive: range.upperBound
        )
    }
}
