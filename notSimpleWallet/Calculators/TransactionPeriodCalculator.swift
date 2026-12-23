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

    static func label(for period: BudgetPeriod, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.timeZone = calendar.timeZone

        if calendar.isDate(period.startDate, inSameDayAs: period.endDate) {
            formatter.dateFormat = "d MMMM yyyy"
            return formatter.string(from: period.startDate)
        }

        let sameYear = calendar.component(.year, from: period.startDate) ==
            calendar.component(.year, from: period.endDate)
        formatter.dateFormat = sameYear ? "d MMMM" : "d MMMM yyyy"
        let start = formatter.string(from: period.startDate)
        formatter.dateFormat = "d MMMM yyyy"
        let end = formatter.string(from: period.endDate)
        return "\(start) – \(end)"
    }
}
