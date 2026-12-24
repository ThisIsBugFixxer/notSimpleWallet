import XCTest
@testable import notSimpleWallet

final class TransactionPeriodCalculatorTests: XCTestCase {
    private let calendar = TestSupport.utc

    func testMonthlyPeriodUsesWalletFinancialStartDay() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .monthly,
            anchorDate: TestSupport.noon(2026, 12, 10),
            customStart: TestSupport.noon(2026, 12, 1),
            customEnd: TestSupport.noon(2026, 12, 31),
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(calendar.component(.year, from: result.startDate), 2026)
        XCTAssertEqual(calendar.component(.month, from: result.startDate), 11)
        XCTAssertEqual(calendar.component(.day, from: result.startDate), 15)
        XCTAssertEqual(calendar.component(.month, from: result.endDate), 12)
        XCTAssertEqual(calendar.component(.day, from: result.endDate), 14)
        XCTAssertEqual(
            TransactionPeriodCalculator.label(for: result, calendar: calendar, locale: Locale(identifier: "en_GB")),
            "15 November – 14 December 2026"
        )
    }

    func testFinancialMonthGroupingUsesWalletStartDayAcrossCalendarMonths() throws {
        let novemberDate = TestSupport.noon(2026, 11, 20)
        let decemberDate = TestSupport.noon(2026, 12, 14)
        let nextFinancialMonthDate = TestSupport.noon(2026, 12, 15)

        let novemberPeriod = try XCTUnwrap(TransactionPeriodCalculator.financialMonth(
            containing: novemberDate,
            walletStartDay: 15,
            calendar: calendar
        ))
        let decemberPeriod = try XCTUnwrap(TransactionPeriodCalculator.financialMonth(
            containing: decemberDate,
            walletStartDay: 15,
            calendar: calendar
        ))
        let nextPeriod = try XCTUnwrap(TransactionPeriodCalculator.financialMonth(
            containing: nextFinancialMonthDate,
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(novemberPeriod, decemberPeriod)
        XCTAssertNotEqual(novemberPeriod.startDate, nextPeriod.startDate)
        XCTAssertEqual(
            TransactionPeriodCalculator.label(for: novemberPeriod, calendar: calendar, locale: Locale(identifier: "en_GB")),
            "15 November – 14 December 2026"
        )
    }

    func testMonthlyPeriodAfterStartDayMovesToCurrentFinancialMonth() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .monthly,
            anchorDate: TestSupport.noon(2026, 12, 20),
            customStart: .distantPast,
            customEnd: .distantFuture,
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(calendar.component(.month, from: result.startDate), 12)
        XCTAssertEqual(calendar.component(.day, from: result.startDate), 15)
        XCTAssertEqual(calendar.component(.month, from: result.endDate), 1)
        XCTAssertEqual(calendar.component(.day, from: result.endDate), 14)
        XCTAssertEqual(calendar.component(.year, from: result.endDate), 2027)
    }

    func testDailyPeriodContainsOnlyTheSelectedCalendarDay() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .daily,
            anchorDate: TestSupport.noon(2026, 12, 16),
            customStart: .distantPast,
            customEnd: .distantFuture,
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(result.startDate, calendar.startOfDay(for: TestSupport.noon(2026, 12, 16)))
        XCTAssertEqual(result.endDate, result.startDate)
        XCTAssertEqual(
            TransactionPeriodCalculator.label(for: result, calendar: calendar, locale: Locale(identifier: "en_GB")),
            "16 December 2026"
        )
    }

    func testAllPeriodHasNoDateBoundary() {
        let result = TransactionPeriodCalculator.period(
            mode: .all,
            anchorDate: TestSupport.noon(2026, 12, 16),
            customStart: .distantPast,
            customEnd: .distantFuture,
            walletStartDay: 15,
            calendar: calendar
        )

        XCTAssertNil(result)
    }

    func testWeeklyPeriodContainsSevenCalendarDays() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .weekly,
            anchorDate: TestSupport.noon(2026, 12, 16),
            customStart: .distantPast,
            customEnd: .distantFuture,
            walletStartDay: 15,
            calendar: calendar
        ))

        let days = calendar.dateComponents(
            [.day],
            from: result.startDate,
            to: result.endDate
        ).day
        XCTAssertEqual(days, 6)
    }

    func testYearlyPeriodUsesCalendarYear() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .yearly,
            anchorDate: TestSupport.noon(2024, 6, 15),
            customStart: .distantPast,
            customEnd: .distantFuture,
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(calendar.component(.year, from: result.startDate), 2024)
        XCTAssertEqual(calendar.component(.month, from: result.startDate), 1)
        XCTAssertEqual(calendar.component(.day, from: result.startDate), 1)
        XCTAssertEqual(calendar.component(.year, from: result.endDate), 2024)
        XCTAssertEqual(calendar.component(.month, from: result.endDate), 12)
        XCTAssertEqual(calendar.component(.day, from: result.endDate), 31)
    }

    func testCustomPeriodNormalisesReversedDateInputs() throws {
        let result = try XCTUnwrap(TransactionPeriodCalculator.period(
            mode: .custom,
            anchorDate: Date(),
            customStart: TestSupport.noon(2026, 12, 20),
            customEnd: TestSupport.noon(2026, 12, 5),
            walletStartDay: 15,
            calendar: calendar
        ))

        XCTAssertEqual(
            result.startDate,
            calendar.startOfDay(for: TestSupport.noon(2026, 12, 5))
        )
        XCTAssertEqual(
            result.endDate,
            calendar.startOfDay(for: TestSupport.noon(2026, 12, 20))
        )
    }
}
