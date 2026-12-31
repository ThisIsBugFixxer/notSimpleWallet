import Foundation

enum RecurringDateCalculator {

    // MARK: - First Occurrence

    /// Returns the first planned date selected in the recurring form.
    static func firstOccurrenceDate(
        scheduleDate: Date,
        frequency: Frequency,
        startOption: RecurrenceStartOption,
        wallet: Wallet,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date? {
        switch frequency.rawValue.lowercased() {
        case "daily", "day":
            let today = calendar.startOfDay(for: now)
            return startOption == .currentPeriod
                ? today
                : calendar.date(byAdding: .day, value: 1, to: today)

        case "weekly", "week":
            guard let currentWeek = weekStart(containing: now, calendar: calendar) else {
                return nil
            }

            let targetWeek = startOption == .currentPeriod
                ? currentWeek
                : calendar.date(byAdding: .day, value: 7, to: currentWeek)

            guard let targetWeek else { return nil }
            return weekdayOccurrence(
                matching: scheduleDate,
                inWeekStarting: targetWeek,
                calendar: calendar
            )

        case "monthly", "month":
            guard let currentPeriod = customMonthStart(
                containing: now,
                startDay: wallet.periodStartDay,
                calendar: calendar
            ) else {
                return nil
            }

            let targetPeriod: Date
            if startOption == .currentPeriod {
                targetPeriod = currentPeriod
            } else {
                guard let nextPeriod = nextCustomMonthStart(
                    after: currentPeriod,
                    startDay: wallet.periodStartDay,
                    calendar: calendar
                ) else {
                    return nil
                }
                targetPeriod = nextPeriod
            }

            return monthlyOccurrence(
                scheduledDay: calendar.component(.day, from: scheduleDate),
                inPeriodStarting: targetPeriod,
                startDay: wallet.periodStartDay,
                calendar: calendar
            )

        case "yearly", "year":
            guard let targetYear = startOption == .currentPeriod
                    ? now
                    : calendar.date(byAdding: .year, value: 1, to: now) else {
                return nil
            }
            return yearlyOccurrence(
                matching: scheduleDate,
                inYearContaining: targetYear,
                calendar: calendar
            )

        default:
            return nil
        }
    }

    // MARK: - Occurrence For The Current Period

    static func occurrenceDate(
        for rule: RecurringTransaction,
        wallet: Wallet,
        asOf date: Date = Date(),
        calendar: Calendar = .current
    ) -> Date? {
        switch rule.frequency.rawValue.lowercased() {
        case "daily", "day":
            return calendar.startOfDay(for: date)

        case "weekly", "week":
            guard let weekStart = weekStart(containing: date, calendar: calendar) else {
                return nil
            }
            return weekdayOccurrence(
                matching: rule.date,
                inWeekStarting: weekStart,
                calendar: calendar
            )

        case "monthly", "month":
            guard let periodStart = customMonthStart(
                containing: date,
                startDay: wallet.periodStartDay,
                calendar: calendar
            ) else {
                return nil
            }
            return monthlyOccurrence(
                scheduledDay: calendar.component(.day, from: rule.date),
                inPeriodStarting: periodStart,
                startDay: wallet.periodStartDay,
                calendar: calendar
            )

        case "yearly", "year":
            return yearlyOccurrence(
                matching: rule.date,
                inYearContaining: date,
                calendar: calendar
            )

        default:
            return nil
        }
    }

    // MARK: - Period Checks

    static func isSamePeriod(
        _ lhs: Date,
        _ rhs: Date,
        frequency: Frequency,
        wallet: Wallet,
        calendar: Calendar = .current
    ) -> Bool {
        guard
            let lhsStart = periodStart(
                containing: lhs,
                frequency: frequency,
                wallet: wallet,
                calendar: calendar
            ),
            let rhsStart = periodStart(
                containing: rhs,
                frequency: frequency,
                wallet: wallet,
                calendar: calendar
            )
        else {
            return false
        }

        return calendar.isDate(lhsStart, inSameDayAs: rhsStart)
    }

    static func isPeriodAfter(
        _ lhs: Date,
        _ rhs: Date,
        frequency: Frequency,
        wallet: Wallet,
        calendar: Calendar = .current
    ) -> Bool {
        guard
            let lhsStart = periodStart(
                containing: lhs,
                frequency: frequency,
                wallet: wallet,
                calendar: calendar
            ),
            let rhsStart = periodStart(
                containing: rhs,
                frequency: frequency,
                wallet: wallet,
                calendar: calendar
            )
        else {
            return false
        }

        return lhsStart > rhsStart
    }

    private static func periodStart(
        containing date: Date,
        frequency: Frequency,
        wallet: Wallet,
        calendar: Calendar
    ) -> Date? {
        switch frequency.rawValue.lowercased() {
        case "daily", "day":
            return calendar.startOfDay(for: date)
        case "weekly", "week":
            return weekStart(containing: date, calendar: calendar)
        case "monthly", "month":
            return customMonthStart(
                containing: date,
                startDay: wallet.periodStartDay,
                calendar: calendar
            )
        case "yearly", "year":
            return calendar.dateInterval(of: .year, for: date)?.start
        default:
            return nil
        }
    }

    // MARK: - Date Helpers

    private static func weekStart(
        containing date: Date,
        calendar: Calendar
    ) -> Date? {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start
    }

    private static func weekdayOccurrence(
        matching scheduleDate: Date,
        inWeekStarting weekStart: Date,
        calendar: Calendar
    ) -> Date? {
        let weekday = calendar.component(.weekday, from: scheduleDate)
        let offset = (weekday - calendar.firstWeekday + 7) % 7

        guard let result = calendar.date(
            byAdding: .day,
            value: offset,
            to: calendar.startOfDay(for: weekStart)
        ) else {
            return nil
        }

        return calendar.startOfDay(for: result)
    }

    /// The scheduled day and month in the calendar year of `date`. A day that
    /// the month lacks, such as 29 February, moves to the month's last day.
    private static func yearlyOccurrence(
        matching scheduleDate: Date,
        inYearContaining date: Date,
        calendar: Calendar
    ) -> Date? {
        let scheduled = calendar.dateComponents([.month, .day], from: scheduleDate)

        guard let month = scheduled.month,
              let day = scheduled.day,
              let yearStart = calendar.dateInterval(of: .year, for: date)?.start,
              let monthStart = calendar.date(byAdding: .month, value: month - 1, to: yearStart) else {
            return nil
        }

        return makeDate(onDay: day, inMonth: monthStart, calendar: calendar)
    }

    /// Calculates the current wallet budget-month start date.
    private static func customMonthStart(
        containing date: Date,
        startDay: Int,
        calendar: Calendar
    ) -> Date? {
        guard let calendarMonth = calendar.dateInterval(
            of: .month,
            for: date
        )?.start,
        let thisMonthStart = makeDate(
            onDay: startDay,
            inMonth: calendarMonth,
            calendar: calendar
        ) else {
            return nil
        }

        if calendar.startOfDay(for: date) >= thisMonthStart {
            return thisMonthStart
        }

        guard let previousMonth = calendar.date(
            byAdding: .month,
            value: -1,
            to: calendarMonth
        ) else {
            return nil
        }

        return makeDate(
            onDay: startDay,
            inMonth: previousMonth,
            calendar: calendar
        )
    }

    private static func nextCustomMonthStart(
        after periodStart: Date,
        startDay: Int,
        calendar: Calendar
    ) -> Date? {
        guard let nextMonth = calendar.date(
            byAdding: .month,
            value: 1,
            to: calendar.dateInterval(of: .month, for: periodStart)?.start ?? periodStart
        ) else {
            return nil
        }

        return makeDate(
            onDay: startDay,
            inMonth: nextMonth,
            calendar: calendar
        )
    }

    /// Places the scheduled day inside the given custom budget month.
    /// If it falls before the period start, it belongs to the following calendar month.
    private static func monthlyOccurrence(
        scheduledDay: Int,
        inPeriodStarting periodStart: Date,
        startDay: Int,
        calendar: Calendar
    ) -> Date? {
        guard
            let periodMonth = calendar.dateInterval(
                of: .month,
                for: periodStart
            )?.start,
            let nextPeriodStart = nextCustomMonthStart(
                after: periodStart,
                startDay: startDay,
                calendar: calendar
            )
        else {
            return nil
        }

        var occurrence = makeDate(
            onDay: scheduledDay,
            inMonth: periodMonth,
            calendar: calendar
        )

        if let candidate = occurrence, candidate < periodStart {
            guard let nextMonth = calendar.date(
                byAdding: .month,
                value: 1,
                to: periodMonth
            ) else {
                return nil
            }
            occurrence = makeDate(
                onDay: scheduledDay,
                inMonth: nextMonth,
                calendar: calendar
            )
        }

        guard let occurrence,
              occurrence >= periodStart,
              occurrence < nextPeriodStart else {
            return nil
        }

        return occurrence
    }

    private static func makeDate(
        onDay day: Int,
        inMonth month: Date,
        calendar: Calendar
    ) -> Date? {
        guard let monthStart = calendar.dateInterval(
            of: .month,
            for: month
        )?.start,
        let days = calendar.range(
            of: .day,
            in: .month,
            for: monthStart
        ) else {
            return nil
        }

        var components = calendar.dateComponents(
            [.era, .year, .month],
            from: monthStart
        )
        components.day = min(max(day, 1), days.count)
        components.hour = 0
        components.minute = 0
        components.second = 0

        return calendar.date(from: components)
    }
}
