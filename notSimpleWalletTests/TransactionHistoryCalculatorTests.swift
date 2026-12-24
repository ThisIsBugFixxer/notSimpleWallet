import XCTest
@testable import notSimpleWallet

final class TransactionHistoryCalculatorTests: XCTestCase {

    private let calendar = TestSupport.utc
    private let wallet = TestSupport.wallet(startDay: 15)

    private func query(
        mode: TransactionPeriodMode = .all,
        sort: TransactionSort = .newest
    ) -> TransactionHistoryQuery {
        TransactionHistoryQuery(
            periodMode: mode,
            anchorDate: TestSupport.noon(2026, 12, 20),
            sort: sort
        )
    }

    private func figures(
        _ transactions: [WalletTransaction],
        categories: [TransactionCategory] = [],
        query: TransactionHistoryQuery
    ) -> TransactionHistoryFigures {
        TransactionHistoryCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            categories: categories,
            query: query,
            calendar: calendar,
            locale: Locale(identifier: "en_GB")
        )
    }

    private func transaction(_ amount: Decimal, _ month: Int, _ day: Int) -> WalletTransaction {
        TestSupport.transaction(amount, on: TestSupport.noon(2026, month, day), wallet: wallet)
    }

    func testMonthlyPeriodUsesWalletStartDayAndIncludesBothEnds() {
        let result = figures(
            [
                transaction(-1, 12, 14),
                transaction(-2, 12, 15),
                transaction(-4, 12, 31),
                TestSupport.transaction(-8, on: TestSupport.noon(2027, 1, 14), wallet: wallet),
                TestSupport.transaction(-16, on: TestSupport.noon(2027, 1, 15), wallet: wallet)
            ],
            query: query(mode: .monthly)
        )

        XCTAssertEqual(result.expenseTotal, 14)
    }

    func testOtherWalletsAreExcluded() {
        let other = TestSupport.wallet()
        let result = figures(
            [TestSupport.transaction(-5, on: TestSupport.noon(2026, 12, 20), wallet: other)],
            query: query()
        )

        XCTAssertTrue(result.transactions.isEmpty)
    }

    func testTypeFilterAndTotals() {
        let transactions = [transaction(-30, 12, 16), transaction(100, 12, 17)]

        let all = figures(transactions, query: query())
        XCTAssertEqual(all.expenseTotal, 30)
        XCTAssertEqual(all.incomeTotal, 100)

        var incomeOnly = query()
        incomeOnly.type = .income
        XCTAssertEqual(figures(transactions, query: incomeOnly).transactions.map(\.amount), [100])
    }

    func testOriginFilter() {
        let recurring = transaction(-9, 12, 16)
        recurring.origin = .recurring
        var request = query()
        request.origin = .recurring

        let result = figures([recurring, transaction(-1, 12, 16)], query: request)

        XCTAssertEqual(result.transactions.map(\.id), [recurring.id])
    }

    func testSearchMatchesNoteOrCategoryNameIgnoringCaseAndSpaces() {
        let food = TestSupport.category("Food")
        let noted = transaction(-1, 12, 16)
        noted.note = "Seafood market"
        let categorised = transaction(-2, 12, 17)
        categorised.categoryID = food.id
        var request = query()
        request.searchText = "  FOOD "

        let result = figures(
            [noted, categorised, transaction(-4, 12, 18)],
            categories: [food],
            query: request
        )

        XCTAssertEqual(result.expenseTotal, 3)
    }

    func testCategorySelectionFiltersListButNotChart() {
        let food = TestSupport.category("Food")
        let bills = TestSupport.category("Bills")
        let lunch = transaction(-10, 12, 16)
        lunch.categoryID = food.id
        let rent = transaction(-500, 12, 17)
        rent.categoryID = bills.id
        var request = query()
        request.categoryIDs = [food.id]

        let result = figures([lunch, rent], categories: [food, bills], query: request)

        XCTAssertEqual(result.transactions.map(\.id), [lunch.id])
        XCTAssertEqual(result.expenseTotal, 10)
        XCTAssertEqual(result.categoryTotals.map(\.amount), [500, 10])
    }

    func testSortOrders() {
        let transactions = [transaction(-50, 12, 16), transaction(200, 12, 17), transaction(-5, 12, 18)]

        func amounts(_ sort: TransactionSort) -> [Decimal] {
            figures(transactions, query: query(sort: sort)).transactions.map(\.amount)
        }

        XCTAssertEqual(amounts(.newest), [-5, 200, -50])
        XCTAssertEqual(amounts(.oldest), [-50, 200, -5])
        XCTAssertEqual(amounts(.largest), [200, -50, -5])
    }

    func testAllHistoryGroupsByFinancialMonthInSortOrder() {
        let transactions = [transaction(-1, 11, 20), transaction(-2, 12, 14), transaction(-3, 12, 15)]

        let newest = figures(transactions, query: query())
        XCTAssertEqual(newest.groups.map { $0.transactions.count }, [1, 2])
        XCTAssertEqual(newest.groups.first?.title, "15 December 2026 – 14 January 2027")

        let oldest = figures(transactions, query: query(sort: .oldest))
        XCTAssertEqual(oldest.groups.map { $0.transactions.count }, [2, 1])
    }

    func testLargestSortAndCustomPeriodHaveNoHeaders() {
        let transactions = [transaction(-1, 12, 16)]
        var custom = query(mode: .custom)
        custom.customStart = TestSupport.noon(2026, 12, 1)
        custom.customEnd = TestSupport.noon(2026, 12, 31)

        for request in [query(sort: .largest), custom] {
            let groups = figures(transactions, query: request).groups
            XCTAssertEqual(groups.count, 1)
            XCTAssertNil(groups.first?.title)
        }
    }

    func testSteppingMonthlyPeriodBackUsesWalletStartDay() throws {
        let period = try XCTUnwrap(figures([], query: query(mode: .monthly)).period)

        let previous = TransactionPeriodCalculator.anchorDate(
            steppingFrom: period,
            by: -1,
            mode: .monthly,
            walletStartDay: 15,
            calendar: calendar
        )

        XCTAssertEqual(previous, calendar.startOfDay(for: TestSupport.noon(2026, 11, 15)))
    }

    func testDateRangeIsNilWhenPeriodEndsBeforeItStarts() {
        let period = BudgetPeriod(
            startDate: TestSupport.noon(2026, 12, 20),
            endDate: TestSupport.noon(2026, 12, 1)
        )

        XCTAssertNil(period.dateRange(calendar: calendar))
    }
}
