import XCTest
@testable import notSimpleWallet

final class RecurringDateCalculatorTests: XCTestCase {

    private let calendar = TestSupport.utc
    private let now = TestSupport.noon(2026, 12, 16)   // a Wednesday

    private func first(
        _ frequency: Frequency,
        _ option: RecurrenceStartOption,
        schedule: Date
    ) -> Date? {
        RecurringDateCalculator.firstOccurrenceDate(
            scheduleDate: schedule,
            frequency: frequency,
            startOption: option,
            wallet: TestSupport.wallet(),
            now: now,
            calendar: calendar
        )
    }

    func testDailyCurrentPeriodStartsToday() {
        XCTAssertEqual(
            first(.daily, .currentPeriod, schedule: now),
            calendar.startOfDay(for: now)
        )
    }

    func testDailyNextPeriodStartsTomorrow() {
        let tomorrow = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: now)
        )

        XCTAssertEqual(first(.daily, .nextPeriod, schedule: now), tomorrow)
    }

    func testWeeklyKeepsTheScheduledWeekday() throws {
        // 2026-12-02 is a Wednesday as well.
        let schedule = TestSupport.noon(2026, 12, 2)

        let current = try XCTUnwrap(first(.weekly, .currentPeriod, schedule: schedule))
        let next = try XCTUnwrap(first(.weekly, .nextPeriod, schedule: schedule))

        XCTAssertEqual(
            calendar.component(.weekday, from: current),
            calendar.component(.weekday, from: schedule)
        )
        XCTAssertEqual(
            calendar.component(.weekday, from: next),
            calendar.component(.weekday, from: schedule)
        )
        XCTAssertEqual(
            calendar.dateComponents([.day], from: current, to: next).day,
            7
        )
    }
}
