import Foundation

enum TransactionPeriodMode: String, CaseIterable, Identifiable {
    case all = "All"
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case yearly = "Yearly"
    case custom = "Custom"

    var id: String { rawValue }
}

enum TransactionPeriodCalculator {
    static func period(
        mode: TransactionPeriodMode,
        anchorDate: Date,
        customStart: Date,
        customEnd: Date,
        walletStartDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod? {
        switch mode {
        case .all:
            // The caller treats this as an unbounded history selection.
            return nil

        case .daily:
            let day = calendar.startOfDay(for: anchorDate)
            return BudgetPeriod(startDate: day, endDate: day)

        case .monthly:
            return financialMonth(
                containing: anchorDate,
                walletStartDay: walletStartDay,
                calendar: calendar
            )

        case .weekly:
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: anchorDate),
                  let end = calendar.date(byAdding: .day, value: -1, to: interval.end) else {
                return nil
            }
            return BudgetPeriod(
                startDate: calendar.startOfDay(for: interval.start),
                endDate: calendar.startOfDay(for: end)
            )

        case .yearly:
            guard let interval = calendar.dateInterval(of: .year, for: anchorDate),
                  let end = calendar.date(byAdding: .day, value: -1, to: interval.end) else {
                return nil
            }
            return BudgetPeriod(
                startDate: calendar.startOfDay(for: interval.start),
                endDate: calendar.startOfDay(for: end)
            )

        case .custom:
            let start = calendar.startOfDay(for: min(customStart, customEnd))
            let end = calendar.startOfDay(for: max(customStart, customEnd))
            return BudgetPeriod(startDate: start, endDate: end)
        }
    }

    /// Resolves a wallet's configured financial month for any transaction date.
    static func financialMonth(
        containing date: Date,
        walletStartDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod? {
        BudgetPeriodCalculator.currentPeriod(
            containing: date,
            startDay: walletStartDay,
            calendar: calendar
        )
    }

    /// The anchor date `offset` periods away from `period`, or nil for the
    /// scopes that cannot be stepped through.
    static func anchorDate(
        steppingFrom period: BudgetPeriod,
        by offset: Int,
        mode: TransactionPeriodMode,
        walletStartDay: Int,
        calendar: Calendar = .current
    ) -> Date? {
        switch mode {
        case .all, .custom:
            return nil
        case .daily:
            return calendar.date(byAdding: .day, value: offset, to: period.startDate)
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: offset, to: period.startDate)
        case .monthly:
            let adjacent = offset < 0
                ? BudgetPeriodCalculator.previousPeriod(
                    before: period,
                    startDay: walletStartDay,
                    calendar: calendar
                )
                : BudgetPeriodCalculator.nextPeriod(
                    after: period,
                    startDay: walletStartDay,
                    calendar: calendar
                )
            return adjacent?.startDate
        case .yearly:
            return calendar.date(byAdding: .year, value: offset, to: period.startDate)
        }
    }

    /// Whether `period` is the one containing `now`, or a later one.
    static func isCurrentOrFuture(
        _ period: BudgetPeriod,
        mode: TransactionPeriodMode,
        walletStartDay: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard let current = self.period(
            mode: mode,
            anchorDate: now,
            customStart: now,
            customEnd: now,
            walletStartDay: walletStartDay,
            calendar: calendar
        ) else { return false }
        return period.startDate >= current.startDate
    }

    static func label(
        for period: BudgetPeriod,
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone

        // Templates let the locale choose the order of day, month and year.
        func string(_ date: Date, _ template: String) -> String {
            formatter.setLocalizedDateFormatFromTemplate(template)
            return formatter.string(from: date)
        }

        if calendar.isDate(period.startDate, inSameDayAs: period.endDate) {
            return string(period.startDate, "dMMMMyyyy")
        }

        let sameYear = calendar.component(.year, from: period.startDate) ==
            calendar.component(.year, from: period.endDate)
        let start = string(period.startDate, sameYear ? "dMMMM" : "dMMMMyyyy")
        let end = string(period.endDate, "dMMMMyyyy")
        return "\(start) – \(end)"
    }
}
