import Foundation

// MARK: - Dashboard Figures

/// Everything the dashboard shows for one wallet in its current period.
struct DashboardFigures {
    let period: BudgetPeriod?
    let periodLabel: String
    let periodTransactions: [WalletTransaction]
    let summary: BudgetSummary?
    let budgetAmount: Decimal
    let totalExpenses: Decimal
    let totalIncome: Decimal
    let netSpending: Decimal
    let remainingBudget: Decimal
    let usageRatio: Double
    let usagePercentage: Int
    let categoryTotals: [CategoryTotal]
    let recentTransactions: [WalletTransaction]
}

// MARK: - Dashboard Calculator

/// Pure calculations behind the dashboard. No SwiftUI and no database access.
enum DashboardCalculator {

    static let recentTransactionLimit = 6

    static func figures(
        wallet: Wallet,
        transactions: [WalletTransaction],
        categories: [TransactionCategory],
        budgetSummaries: [BudgetSummary],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DashboardFigures {

        let period = BudgetPeriodCalculator.currentPeriod(
            containing: now,
            startDay: wallet.periodStartDay
        )

        let periodTransactions = transactionsInPeriod(
            period,
            walletID: wallet.id,
            transactions: transactions,
            calendar: calendar
        )

        let summary = currentSummary(
            period: period,
            walletID: wallet.id,
            summaries: budgetSummaries,
            calendar: calendar
        )

        // A summary is only trusted while it is not marked dirty.
        let freshSummary: BudgetSummary? = {
            guard let summary, !summary.isDirty else { return nil }
            return summary
        }()

        let budgetAmount = freshSummary?.budgetAmount ?? wallet.budgetAmount

        let totalExpenses = freshSummary?.totalExpenses
            ?? periodTransactions.reduce(Decimal.zero) { total, transaction in
                transaction.amount < 0 ? total - transaction.amount : total
            }

        let totalIncome = freshSummary?.totalIncome
            ?? periodTransactions.reduce(Decimal.zero) { total, transaction in
                transaction.amount > 0 ? total + transaction.amount : total
            }

        let netSpending = freshSummary?.netSpending ?? (totalExpenses - totalIncome)

        let remainingBudget = freshSummary?.remainingBudget ?? (budgetAmount - netSpending)

        let ratio = usageRatio(netSpending: netSpending, budgetAmount: budgetAmount)

        return DashboardFigures(
            period: period,
            periodLabel: periodLabel(for: period),
            periodTransactions: periodTransactions,
            summary: summary,
            budgetAmount: budgetAmount,
            totalExpenses: totalExpenses,
            totalIncome: totalIncome,
            netSpending: netSpending,
            remainingBudget: remainingBudget,
            usageRatio: ratio,
            usagePercentage: Int((ratio * 100).rounded()),
            categoryTotals: categoryTotals(
                transactions: periodTransactions,
                categories: categories
            ),
            recentTransactions: Array(periodTransactions.prefix(recentTransactionLimit))
        )
    }

    // MARK: - Period Transactions

    static func transactionsInPeriod(
        _ period: BudgetPeriod?,
        walletID: UUID,
        transactions: [WalletTransaction],
        calendar: Calendar = .current
    ) -> [WalletTransaction] {

        guard let period else { return [] }

        let startDate = calendar.startOfDay(for: period.startDate)

        guard let endDateExclusive = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: period.endDate)
        ) else {
            return []
        }

        return transactions
            .filter { transaction in
                transaction.walletID == walletID &&
                transaction.date >= startDate &&
                transaction.date < endDateExclusive
            }
            .sorted { $0.date > $1.date }
    }

    // MARK: - Summary Lookup

    static func currentSummary(
        period: BudgetPeriod?,
        walletID: UUID,
        summaries: [BudgetSummary],
        calendar: Calendar = .current
    ) -> BudgetSummary? {

        guard let period else { return nil }

        let periodStart = calendar.startOfDay(for: period.startDate)

        return summaries.first {
            $0.walletID == walletID &&
            $0.periodStartDate == periodStart
        }
    }

    // MARK: - Labels

    static func periodLabel(for period: BudgetPeriod?) -> String {
        guard let period else { return "Current period" }

        return "\(period.startDate.formatted(date: .abbreviated, time: .omitted)) – \(period.endDate.formatted(date: .abbreviated, time: .omitted))"
    }

    // MARK: - Usage

    static func usageRatio(netSpending: Decimal, budgetAmount: Decimal) -> Double {
        guard budgetAmount > 0 else { return 0 }

        return NSDecimalNumber(decimal: netSpending / budgetAmount).doubleValue
    }

    // MARK: - Spending Categories

    static func categoryTotals(
        transactions: [WalletTransaction],
        categories: [TransactionCategory]
    ) -> [CategoryTotal] {

        let expenseTransactions = transactions.filter { $0.amount < 0 }

        return categories.compactMap { category in
            let matchingTransactions = expenseTransactions.filter { transaction in
                if transaction.categoryID == category.id {
                    return true
                }

                // Compatibility for any older records not yet linked to a category ID.
                return transaction.categoryID == nil &&
                    transaction.category.rawValue.caseInsensitiveCompare(category.name) == .orderedSame
            }

            let amount = matchingTransactions.reduce(Decimal.zero) { total, transaction in
                total - transaction.amount
            }

            guard amount > 0 else { return nil }
            return CategoryTotal(category: category, amount: amount)
        }
        .sorted { $0.amount > $1.amount }
    }

    /// Resolves the current user-defined category name for a transaction.
    static func categoryName(
        for transaction: TransactionSnapshot,
        categories: [TransactionCategory]
    ) -> String {
        guard let categoryID = transaction.categoryID else {
            return transaction.category.rawValue
        }
        return categories.first(where: { $0.id == categoryID })?.name
            ?? transaction.category.rawValue
    }
}
