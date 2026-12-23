import Foundation

// MARK: - Budget Period

struct BudgetPeriod: Equatable {
    let startDate: Date
    let endDate: Date
}

extension BudgetPeriod {

    /// The period as dates: from the start of the first day up to, but not
    /// including, the day after the last one. `endDate` itself is included.
    func dateRange(calendar: Calendar = .current) -> Range<Date>? {
        let start = calendar.startOfDay(for: startDate)

        guard let endExclusive = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: endDate)
        ), start < endExclusive else {
            return nil
        }

        return start..<endExclusive
    }
}

// MARK: - Budget Period Calculator

enum BudgetPeriodCalculator {

    // MARK: Current Period

    static func currentPeriod(
        containing date: Date,
        startDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod? {

        guard FinancialPeriodRules.isValidStartDay(startDay) else {
            return nil
        }

        // Find the first day of the current calendar month.

        guard let currentMonth = calendar.dateInterval(
            of: .month,
            for: date
        )?.start else {
            return nil
        }

        // Calculate the configured start date in this month.

        guard let currentMonthStart = periodStartDate(
            inMonth: currentMonth,
            startDay: startDay,
            calendar: calendar
        ) else {
            return nil
        }

        let periodStart: Date

        if date >= currentMonthStart {
            // The current month's period has already started.
            periodStart = currentMonthStart

        } else {
            // The current month's period has not started yet.
            // Use the previous month's start date.

            guard let previousMonth = calendar.date(
                byAdding: .month,
                value: -1,
                to: currentMonth
            ),
            let previousMonthStart = periodStartDate(
                inMonth: previousMonth,
                startDay: startDay,
                calendar: calendar
            ) else {
                return nil
            }

            periodStart = previousMonthStart
        }

        return makePeriod(
            starting: periodStart,
            startDay: startDay,
            calendar: calendar
        )
    }

    // MARK: Next Period

    static func nextPeriod(
        after period: BudgetPeriod,
        startDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod? {

        guard let nextDay = calendar.date(
            byAdding: .day,
            value: 1,
            to: period.endDate
        ) else {
            return nil
        }

        return currentPeriod(
            containing: nextDay,
            startDay: startDay,
            calendar: calendar
        )
    }

    // MARK: Previous Period

    static func previousPeriod(
        before period: BudgetPeriod,
        startDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod? {

        guard let previousDay = calendar.date(
            byAdding: .day,
            value: -1,
            to: period.startDate
        ) else {
            return nil
        }

        return currentPeriod(
            containing: previousDay,
            startDay: startDay,
            calendar: calendar
        )
    }

    // MARK: Create Period

    private static func makePeriod(
        starting startDate: Date,
        startDay: Int,
        calendar: Calendar
    ) -> BudgetPeriod? {

        // Find the month containing the period start.

        guard let currentMonth = calendar.dateInterval(
            of: .month,
            for: startDate
        )?.start,

        // Move to the next calendar month.

        let nextMonth = calendar.date(
            byAdding: .month,
            value: 1,
            to: currentMonth
        ),

        // Calculate the next period's start date.

        let nextPeriodStart = periodStartDate(
            inMonth: nextMonth,
            startDay: startDay,
            calendar: calendar
        ),

        // The period ends one day before the next period.

        let endDate = calendar.date(
            byAdding: .day,
            value: -1,
            to: nextPeriodStart
        ) else {
            return nil
        }

        return BudgetPeriod(
            startDate: startDate,
            endDate: endDate
        )
    }

    // MARK: Calculate Period Start Date

    private static func periodStartDate(
        inMonth month: Date,
        startDay: Int,
        calendar: Calendar
    ) -> Date? {

        guard let effectiveDay = FinancialPeriodRules.effectiveStartDay(
            anchorDay: startDay,
            inMonth: month,
            calendar: calendar
        ),
        let monthStart = calendar.dateInterval(
            of: .month,
            for: month
        )?.start else {
            return nil
        }

        // Calendar months are calculated from day zero plus
        // the effective start day minus one.

        return calendar.date(
            byAdding: .day,
            value: effectiveDay - 1,
            to: monthStart
        )
    }
}

