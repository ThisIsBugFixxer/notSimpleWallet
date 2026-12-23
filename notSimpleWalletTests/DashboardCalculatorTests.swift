import XCTest
@testable import notSimpleWallet

final class DashboardCalculatorTests: XCTestCase {

    // Mid-month noon dates stay inside December in every time zone.
    private let now = TestSupport.noon(2026, 12, 15)

    private func figures(
        wallet: Wallet,
        transactions: [WalletTransaction] = [],
        categories: [TransactionCategory] = [],
        summaries: [BudgetSummary] = []
    ) -> DashboardFigures {
        DashboardCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            categories: categories,
            budgetSummaries: summaries,
            now: now
        )
    }

    // MARK: - Live Totals

    func testEmptyWalletUsesWalletBudget() {
        let wallet = TestSupport.wallet(budget: 1000)
        let result = figures(wallet: wallet)

        XCTAssertEqual(result.budgetAmount, 1000)
        XCTAssertEqual(result.totalExpenses, 0)
        XCTAssertEqual(result.totalIncome, 0)
        XCTAssertEqual(result.remainingBudget, 1000)
        XCTAssertEqual(result.usageRatio, 0)
        XCTAssertEqual(result.usagePercentage, 0)
        XCTAssertTrue(result.categoryTotals.isEmpty)
    }

    func testTotalsFromTransactionsWithoutSummary() {
        let wallet = TestSupport.wallet(budget: 1000)
        let transactions = [
            TestSupport.transaction(-200, on: TestSupport.noon(2026, 12, 10), wallet: wallet),
            TestSupport.transaction(-100, on: TestSupport.noon(2026, 12, 11), wallet: wallet),
            TestSupport.transaction(50, on: TestSupport.noon(2026, 12, 12), wallet: wallet)
        ]

        let result = figures(wallet: wallet, transactions: transactions)

        XCTAssertEqual(result.totalExpenses, 300)
        XCTAssertEqual(result.totalIncome, 50)
        XCTAssertEqual(result.netSpending, 250)
        XCTAssertEqual(result.remainingBudget, 750)
        XCTAssertEqual(result.usageRatio, 0.25, accuracy: 0.0001)
        XCTAssertEqual(result.usagePercentage, 25)
    }

    func testIgnoresOtherWalletsAndOtherPeriods() {
        let wallet = TestSupport.wallet()
        let other = TestSupport.wallet()
        let transactions = [
            TestSupport.transaction(-10, on: TestSupport.noon(2026, 12, 10), wallet: wallet),
            TestSupport.transaction(-999, on: TestSupport.noon(2026, 12, 10), wallet: other),
            TestSupport.transaction(-999, on: TestSupport.noon(2026, 11, 20), wallet: wallet),
            TestSupport.transaction(-999, on: TestSupport.noon(2027, 1, 5), wallet: wallet)
        ]

        let result = figures(wallet: wallet, transactions: transactions)

        XCTAssertEqual(result.totalExpenses, 10)
        XCTAssertEqual(result.periodTransactions.count, 1)
    }

    func testZeroBudgetGivesZeroUsage() {
        let wallet = TestSupport.wallet(budget: 0)
        let transactions = [
            TestSupport.transaction(-50, on: TestSupport.noon(2026, 12, 10), wallet: wallet)
        ]

        let result = figures(wallet: wallet, transactions: transactions)

        XCTAssertEqual(result.usageRatio, 0)
        XCTAssertEqual(result.remainingBudget, -50)
    }

    func testRecentTransactionsAreNewestFirstAndLimited() {
        let wallet = TestSupport.wallet()
        let transactions = (1...9).map { day in
            TestSupport.transaction(-1, on: TestSupport.noon(2026, 12, day), wallet: wallet)
        }

        let result = figures(wallet: wallet, transactions: transactions)

        XCTAssertEqual(
            result.recentTransactions.count,
            DashboardCalculator.recentTransactionLimit
        )
        XCTAssertEqual(
            result.recentTransactions.first?.date,
            TestSupport.noon(2026, 12, 9)
        )
    }

    // MARK: - Budget Summary

    private func summary(
        for wallet: Wallet,
        dirty: Bool
    ) -> BudgetSummary {
        let period = BudgetPeriodCalculator.currentPeriod(
            containing: now,
            startDay: wallet.periodStartDay
        )!

        let summary = BudgetSummary(
            walletID: wallet.id,
            periodStartDate: Calendar.current.startOfDay(for: period.startDate),
            periodEndDateExclusive: period.endDate,
            budgetAmount: 500,
            totalExpenses: 111,
            totalIncome: 22,
            netSpending: 89,
            remainingBudget: 411
        )
        summary.isDirty = dirty
        return summary
    }

    func testFreshSummaryIsUsed() {
        let wallet = TestSupport.wallet(budget: 1000)
        let transactions = [
            TestSupport.transaction(-300, on: TestSupport.noon(2026, 12, 10), wallet: wallet)
        ]

        let result = figures(
            wallet: wallet,
            transactions: transactions,
            summaries: [summary(for: wallet, dirty: false)]
        )

        XCTAssertEqual(result.budgetAmount, 500)
        XCTAssertEqual(result.totalExpenses, 111)
        XCTAssertEqual(result.totalIncome, 22)
        XCTAssertEqual(result.remainingBudget, 411)
    }

    func testDirtySummaryFallsBackToLiveTransactions() {
        let wallet = TestSupport.wallet(budget: 1000)
        let transactions = [
            TestSupport.transaction(-300, on: TestSupport.noon(2026, 12, 10), wallet: wallet)
        ]

        let result = figures(
            wallet: wallet,
            transactions: transactions,
            summaries: [summary(for: wallet, dirty: true)]
        )

        XCTAssertEqual(result.budgetAmount, 1000)
        XCTAssertEqual(result.totalExpenses, 300)
        XCTAssertEqual(result.remainingBudget, 700)
    }

    // MARK: - Categories

    func testCategoryTotalsOnlyCountExpensesAndAreSortedDescending() {
        let wallet = TestSupport.wallet()
        let food = TestSupport.category("Food")
        let travel = TestSupport.category("Travel")
        let salary = TestSupport.category("Salary")

        let transactions = [
            TestSupport.transaction(-20, on: TestSupport.noon(2026, 12, 10), wallet: wallet, categoryID: food.id),
            TestSupport.transaction(-80, on: TestSupport.noon(2026, 12, 11), wallet: wallet, categoryID: travel.id),
            TestSupport.transaction(-30, on: TestSupport.noon(2026, 12, 12), wallet: wallet, categoryID: food.id),
            TestSupport.transaction(500, on: TestSupport.noon(2026, 12, 13), wallet: wallet, categoryID: salary.id)
        ]

        let totals = DashboardCalculator.categoryTotals(
            transactions: transactions,
            categories: [food, travel, salary]
        )

        XCTAssertEqual(totals.map { $0.category.name }, ["Travel", "Food"])
        XCTAssertEqual(totals.map { $0.amount }, [80, 50])
    }

    func testLegacyTransactionsMatchCategoryByName() {
        let wallet = TestSupport.wallet()
        let other = TestSupport.category("Other")

        let legacy = TestSupport.transaction(
            -15,
            on: TestSupport.noon(2026, 12, 10),
            wallet: wallet,
            categoryID: nil,
            category: .other
        )

        let totals = DashboardCalculator.categoryTotals(
            transactions: [legacy],
            categories: [other]
        )

        XCTAssertEqual(totals.count, 1)
        XCTAssertEqual(totals.first?.amount, 15)
    }

    func testCategoryNameResolution() {
        let wallet = TestSupport.wallet()
        let food = TestSupport.category("Food")

        let linked = TestSupport.transaction(
            -5, on: TestSupport.noon(2026, 12, 10), wallet: wallet, categoryID: food.id
        )
        let unlinked = TestSupport.transaction(
            -5, on: TestSupport.noon(2026, 12, 10), wallet: wallet, categoryID: nil, category: .other
        )

        XCTAssertEqual(
            DashboardCalculator.categoryName(for: TransactionSnapshot(linked), categories: [food]),
            "Food"
        )
        XCTAssertEqual(
            DashboardCalculator.categoryName(for: TransactionSnapshot(unlinked), categories: [food]),
            SpendingCategory.other.rawValue
        )
    }

    func testPeriodUsesTheGivenCalendar() {
        var calendar = TestSupport.utc
        calendar.timeZone = TimeZone(secondsFromGMT: 13 * 3600)!
        let now = TestSupport.noon(2026, 12, 15)

        let result = DashboardCalculator.figures(
            wallet: TestSupport.wallet(),
            transactions: [],
            categories: [],
            budgetSummaries: [],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(
            result.period,
            BudgetPeriodCalculator.currentPeriod(containing: now, startDay: 1, calendar: calendar)
        )
    }
}
