import Foundation

/// Recurring money in one period: payments already added plus those still to come.
struct RecurringTotalFigures {
    let period: BudgetPeriod?
    let expenseTotal: Decimal
    let incomeTotal: Decimal
    let categoryTotals: [CategoryTotal]
}

/// Pure calculations behind the recurring totals. No SwiftUI, no database access.
enum RecurringTotalCalculator {

    static let modes: [TransactionPeriodMode] = [.daily, .weekly, .monthly, .yearly]

    private struct Item {
        let amount: Decimal
        let categoryID: UUID?
        let legacyName: String
    }

    static func figures(
        wallet: Wallet,
        transactions: [WalletTransaction],
        rules: [RecurringTransaction],
        categories: [TransactionCategory],
        mode: TransactionPeriodMode,
        anchorDate: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> RecurringTotalFigures {

        let period = TransactionPeriodCalculator.period(
            mode: mode,
            anchorDate: anchorDate,
            customStart: anchorDate,
            customEnd: anchorDate,
            walletStartDay: wallet.periodStartDay,
            calendar: calendar
        )

        guard let range = period?.dateRange(calendar: calendar) else {
            return RecurringTotalFigures(period: period, expenseTotal: 0, incomeTotal: 0, categoryTotals: [])
        }

        var items = transactions
            .filter { $0.walletID == wallet.id && $0.origin == .recurring && range.contains($0.date) }
            .map { Item(amount: $0.amount, categoryID: $0.categoryID, legacyName: $0.category.rawValue) }

        for rule in rules where rule.walletID == wallet.id {
            let count = upcomingCount(of: rule, in: range, wallet: wallet, now: now, calendar: calendar)
            items += Array(
                repeating: Item(amount: rule.amount, categoryID: rule.categoryID, legacyName: rule.category.rawValue),
                count: count
            )
        }

        let expenses = items.filter { $0.amount < 0 }

        let byCategory = Dictionary(grouping: expenses) { item in
            TransactionCategoryResolver.matchingCategory(
                categoryID: item.categoryID,
                legacyName: item.legacyName,
                categories: categories
            )?.id
        }

        let categoryTotals = categories
            .compactMap { category -> CategoryTotal? in
                guard let matches = byCategory[category.id] else { return nil }
                return CategoryTotal(category: category, amount: matches.reduce(Decimal.zero) { $0 - $1.amount })
            }
            .sorted { $0.amount > $1.amount }

        return RecurringTotalFigures(
            period: period,
            expenseTotal: expenses.reduce(Decimal.zero) { $0 - $1.amount },
            incomeTotal: items.reduce(Decimal.zero) { $1.amount > 0 ? $0 + $1.amount : $0 },
            categoryTotals: categoryTotals
        )
    }

    /// Occurrences in `range` that the generator has yet to add. It never
    /// backfills, so nothing before the current period is counted.
    private static func upcomingCount(
        of rule: RecurringTransaction,
        in range: Range<Date>,
        wallet: Wallet,
        now: Date,
        calendar: Calendar
    ) -> Int {
        var cursor = max(now, range.lowerBound)
        var count = 0

        while cursor < range.upperBound {
            if let date = RecurringDateCalculator.occurrenceDate(
                for: rule, wallet: wallet, asOf: cursor, calendar: calendar
            ), range.contains(date), isPending(rule, on: date, wallet: wallet, calendar: calendar) {
                count += 1
            }

            guard let next = nextPeriodStart(
                after: cursor, frequency: rule.frequency, wallet: wallet, calendar: calendar
            ), next > cursor else { break }
            cursor = next
        }

        return count
    }

    /// The same checks `RecurringTransactionGenerator` makes before adding one.
    private static func isPending(
        _ rule: RecurringTransaction,
        on date: Date,
        wallet: Wallet,
        calendar: Calendar
    ) -> Bool {
        guard let last = rule.lastGeneratedDate else {
            return calendar.startOfDay(for: date) >= calendar.startOfDay(for: rule.date)
        }

        return !RecurringDateCalculator.isSamePeriod(
            last, date, frequency: rule.frequency, wallet: wallet, calendar: calendar
        ) && !RecurringDateCalculator.isPeriodAfter(
            last, date, frequency: rule.frequency, wallet: wallet, calendar: calendar
        )
    }

    private static func nextPeriodStart(
        after date: Date,
        frequency: Frequency,
        wallet: Wallet,
        calendar: Calendar
    ) -> Date? {
        switch frequency {
        case .daily:
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
        case .weekly:
            return calendar.dateInterval(of: .weekOfYear, for: date)?.end
        case .monthly:
            return BudgetPeriodCalculator.currentPeriod(
                containing: date, startDay: wallet.periodStartDay, calendar: calendar
            )?.dateRange(calendar: calendar)?.upperBound
        case .yearly:
            // Yearly rules are not generated yet.
            return nil
        }
    }
}
