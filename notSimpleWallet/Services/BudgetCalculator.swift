
import Foundation
import SwiftData

@MainActor
final class BudgetCalculator {

    private let context: ModelContext
    private let recurringTransactionGenerator: RecurringTransactionGenerator

    init(context: ModelContext) {
        self.context = context
        self.recurringTransactionGenerator = RecurringTransactionGenerator(
            context: context
        )
    }

    // MARK: - Refresh Budget

    func refreshBudget(
        for wallet: Wallet,
        asOf date: Date = Date(),
        calendar: Calendar = .current
    ) throws -> BudgetSummary {

        let walletID = wallet.id

        // 1. Generate any missing recurring transactions.
        try recurringTransactionGenerator.generateMissingTransactions(
            for: wallet,
            through: date,
            calendar: calendar
        )

        // 2. Calculate the current financial period.
        guard let period = BudgetPeriodCalculator.currentPeriod(
            containing: date,
            startDay: wallet.periodStartDay,
            calendar: calendar
        ) else {
            throw BudgetCalculatorError.invalidPeriod
        }

        let periodStart = calendar.startOfDay(
            for: period.startDate
        )

        // Your BudgetPeriod.endDate is inclusive.
        // Convert it to an exclusive end date for database filtering.
        guard let periodEndExclusive = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: period.endDate)
        ) else {
            throw BudgetCalculatorError.invalidPeriod
        }

        // 3. Fetch transactions in the current financial period.
        let descriptor = FetchDescriptor<WalletTransaction>(
            predicate: #Predicate {
                $0.walletID == walletID &&
                $0.date >= periodStart &&
                $0.date < periodEndExclusive
            }
        )

        let transactions = try context.fetch(descriptor)

        // 4. Calculate total expenses.
        let totalExpenses = transactions.reduce(Decimal.zero) {
            total, transaction in

            transaction.amount < 0
                ? total - transaction.amount
                : total
        }

        // 5. Calculate total income.
        let totalIncome = transactions.reduce(Decimal.zero) {
            total, transaction in

            transaction.amount > 0
                ? total + transaction.amount
                : total
        }

        // 6. Calculate budget figures.
        let budgetAmount = wallet.budgetAmount
        let netSpending = totalExpenses - totalIncome
        let remainingBudget = budgetAmount - netSpending

        // 7. Find an existing summary for this period.
        let summaryDescriptor = FetchDescriptor<BudgetSummary>(
            predicate: #Predicate {
                $0.walletID == walletID &&
                $0.periodStartDate == periodStart
            }
        )

        let existingSummary = try context.fetch(
            summaryDescriptor
        ).first

        let summary: BudgetSummary

        if let existingSummary {

            // Update existing summary.
            existingSummary.periodEndDateExclusive = periodEndExclusive
            existingSummary.budgetAmount = budgetAmount
            existingSummary.totalExpenses = totalExpenses
            existingSummary.totalIncome = totalIncome
            existingSummary.netSpending = netSpending
            existingSummary.remainingBudget = remainingBudget
            existingSummary.calculatedAt = Date()
            existingSummary.isDirty = false

            summary = existingSummary

        } else {

            // Create a new summary.
            let newSummary = BudgetSummary(
                walletID: walletID,
                periodStartDate: periodStart,
                periodEndDateExclusive: periodEndExclusive,
                budgetAmount: budgetAmount,
                totalExpenses: totalExpenses,
                totalIncome: totalIncome,
                netSpending: netSpending,
                remainingBudget: remainingBudget
            )

            context.insert(newSummary)
            summary = newSummary
        }

        // 8. Save the summary.
        try context.save()

        return summary
    }
}

// MARK: - Errors

enum BudgetCalculatorError: LocalizedError {

    case invalidPeriod

    var errorDescription: String? {
        switch self {
        case .invalidPeriod:
            return "Unable to calculate the wallet's financial period."
        }
    }
}

