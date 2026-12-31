import Foundation

/// Figures shown on the Budgets screen for one wallet.
struct BudgetScreenFigures {
    let period: BudgetPeriod?
    let summary: BudgetSummary?
    let budgetAmount: Decimal
    let expenses: Decimal
    let income: Decimal
    let netSpending: Decimal
    let remainingBudget: Decimal
    let usageRatio: Double
    let usagePercentage: Int
}

/// Pure calculations behind the Budgets screen. No SwiftUI, no database access.
enum BudgetScreenCalculator {

    static func figures(
        wallet: Wallet,
        summaries: [BudgetSummary],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> BudgetScreenFigures {

        let period = BudgetPeriodCalculator.currentPeriod(
            containing: now,
            startDay: wallet.periodStartDay,
            calendar: calendar
        )

        let summary = DashboardCalculator.currentSummary(
            period: period,
            walletID: wallet.id,
            summaries: summaries,
            calendar: calendar
        )

        let budgetAmount = summary?.budgetAmount ?? wallet.budgetAmount
        let expenses = summary?.totalExpenses ?? .zero
        let income = summary?.totalIncome ?? .zero
        let netSpending = summary?.netSpending ?? (expenses - income)
        let remainingBudget = summary?.remainingBudget ?? (budgetAmount - netSpending)

        let usageRatio = DashboardCalculator.usageRatio(
            netSpending: netSpending,
            budgetAmount: budgetAmount
        )

        return BudgetScreenFigures(
            period: period,
            summary: summary,
            budgetAmount: budgetAmount,
            expenses: expenses,
            income: income,
            netSpending: netSpending,
            remainingBudget: remainingBudget,
            usageRatio: usageRatio,
            usagePercentage: Int((usageRatio * 100).rounded())
        )
    }

    /// Expenses minus income for this period, leaving out recurring transactions.
    static func normalNetSpending(
        wallet: Wallet,
        transactions: [WalletTransaction],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Decimal {
        let period = BudgetPeriodCalculator.currentPeriod(
            containing: now,
            startDay: wallet.periodStartDay,
            calendar: calendar
        )

        return DashboardCalculator.transactionsInPeriod(
            period,
            walletID: wallet.id,
            transactions: transactions,
            calendar: calendar
        )
        .filter { $0.origin != .recurring }
        .reduce(Decimal.zero) { $0 - $1.amount }
    }
}
