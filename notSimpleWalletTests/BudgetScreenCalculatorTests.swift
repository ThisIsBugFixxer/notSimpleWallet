import XCTest
@testable import notSimpleWallet

final class BudgetScreenCalculatorTests: XCTestCase {

    private let now = TestSupport.noon(2026, 12, 15)

    func testWithoutSummaryUsesWalletBudgetAndZeroTotals() {
        let wallet = TestSupport.wallet(budget: 800)

        let result = BudgetScreenCalculator.figures(
            wallet: wallet,
            summaries: [],
            now: now
        )

        XCTAssertEqual(result.budgetAmount, 800)
        XCTAssertEqual(result.expenses, 0)
        XCTAssertEqual(result.income, 0)
        XCTAssertEqual(result.remainingBudget, 800)
        XCTAssertEqual(result.usagePercentage, 0)
        XCTAssertNotNil(result.period)
    }

    func testSummaryValuesAreUsedEvenWhenDirty() {
        let wallet = TestSupport.wallet(budget: 800)
        let period = BudgetPeriodCalculator.currentPeriod(
            containing: now,
            startDay: wallet.periodStartDay
        )!

        let summary = BudgetSummary(
            walletID: wallet.id,
            periodStartDate: Calendar.current.startOfDay(for: period.startDate),
            periodEndDateExclusive: period.endDate,
            budgetAmount: 1000,
            totalExpenses: 250,
            totalIncome: 50,
            netSpending: 200,
            remainingBudget: 800
        )
        summary.isDirty = true

        let result = BudgetScreenCalculator.figures(
            wallet: wallet,
            summaries: [summary],
            now: now
        )

        XCTAssertEqual(result.budgetAmount, 1000)
        XCTAssertEqual(result.expenses, 250)
        XCTAssertEqual(result.income, 50)
        XCTAssertEqual(result.netSpending, 200)
        XCTAssertEqual(result.remainingBudget, 800)
        XCTAssertEqual(result.usagePercentage, 20)
    }

    func testPeriodUsesTheGivenCalendar() {
        var calendar = TestSupport.utc
        calendar.timeZone = TimeZone(secondsFromGMT: 13 * 3600)!
        let now = TestSupport.noon(2026, 12, 15)

        let result = BudgetScreenCalculator.figures(
            wallet: TestSupport.wallet(),
            summaries: [],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(
            result.period,
            BudgetPeriodCalculator.currentPeriod(containing: now, startDay: 1, calendar: calendar)
        )
    }
}
