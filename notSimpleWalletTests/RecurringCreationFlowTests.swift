import XCTest
import SwiftData
@testable import notSimpleWallet

/// Runs the real managers against an in-memory database, the same way the
/// Add Transaction screen does, and checks what the dashboard would show.
@MainActor
final class RecurringCreationFlowTests: XCTestCase {

    private func makeDependencies() throws -> (AppDependencies, Wallet) {
        let dependencies = try AppDependencies(inMemory: true)
        let wallet = Wallet(
            name: "Test",
            currencyCode: .gbp,
            budgetAmount: 1000,
            periodStartDay: 1
        )
        dependencies.modelContainer.mainContext.insert(wallet)
        try dependencies.modelContainer.mainContext.save()
        return (dependencies, wallet)
    }

    private func dashboardFigures(
        _ dependencies: AppDependencies,
        wallet: Wallet
    ) throws -> DashboardFigures {
        let context = dependencies.modelContainer.mainContext
        return DashboardCalculator.figures(
            wallet: wallet,
            transactions: try context.fetch(FetchDescriptor<WalletTransaction>()),
            categories: [],
            budgetSummaries: try context.fetch(FetchDescriptor<BudgetSummary>())
        )
    }

    func testRegularTransactionAppearsInDashboardFigures() throws {
        let (dependencies, wallet) = try makeDependencies()

        _ = try dependencies.transactionManager.createTransaction(
            amount: 40,
            direction: .expense,
            category: .food,
            walletID: wallet.id
        )

        let figures = try dashboardFigures(dependencies, wallet: wallet)
        XCTAssertEqual(figures.totalExpenses, 40)
    }

    func testMonthlyRecurringRuleCreatedForCurrentPeriodAppearsInDashboardFigures() throws {
        let (dependencies, wallet) = try makeDependencies()
        _ = try dependencies.recurringTransactionManager.createRecurringRule(
            amount: 25,
            direction: .expense,
            date: Date(),
            category: .bills,
            walletID: wallet.id,
            frequency: .monthly,
            startOption: .currentPeriod
        )

        let context = dependencies.modelContainer.mainContext
        let transactions = try context.fetch(FetchDescriptor<WalletTransaction>())

        XCTAssertEqual(transactions.count, 1, "The first occurrence should be created immediately")
        XCTAssertEqual(transactions.first?.origin, .recurring)

        let figures = try dashboardFigures(dependencies, wallet: wallet)
        XCTAssertEqual(figures.periodTransactions.count, 1)
        XCTAssertEqual(figures.totalExpenses, 25)
    }

    func testDailyAndWeeklyRulesAppearInDashboardFigures() throws {
        for frequency in [Frequency.daily, Frequency.weekly] {
            let (dependencies, wallet) = try makeDependencies()

            _ = try dependencies.recurringTransactionManager.createRecurringRule(
                amount: 10,
                direction: .expense,
                date: Date(),
                category: .food,
                walletID: wallet.id,
                frequency: frequency,
                startOption: .currentPeriod
            )

            let figures = try dashboardFigures(dependencies, wallet: wallet)
            XCTAssertEqual(figures.totalExpenses, 10, "\(frequency)")
        }
    }

    func testFiguresStayCorrectAfterDeletingAnotherTransaction() throws {
        let (dependencies, wallet) = try makeDependencies()

        let regular = try dependencies.transactionManager.createTransaction(
            amount: 5,
            direction: .expense,
            category: .food,
            walletID: wallet.id
        )

        _ = try dependencies.recurringTransactionManager.createRecurringRule(
            amount: 25,
            direction: .expense,
            date: Date(),
            category: .bills,
            walletID: wallet.id,
            frequency: .monthly,
            startOption: .currentPeriod
        )

        let before = try dashboardFigures(dependencies, wallet: wallet)

        try dependencies.transactionManager.deleteTransaction(regular)

        let after = try dashboardFigures(dependencies, wallet: wallet)

        XCTAssertEqual(before.totalExpenses, 30)
        XCTAssertEqual(after.totalExpenses, 25)
    }

    func testEditingWalletBudgetMarksCachedSummaryDirty() throws {
        let (dependencies, wallet) = try makeDependencies()
        let summary = try dependencies.cacheManager.budgetSummary(for: wallet)
        XCTAssertFalse(summary.isDirty)

        try dependencies.walletManager.updateWallet(
            wallet,
            name: wallet.name,
            currencyCode: wallet.currencyCode,
            budgetAmount: 2000,
            periodStartDay: wallet.periodStartDay
        )

        let summaries = try dependencies.modelContainer.mainContext
            .fetch(FetchDescriptor<BudgetSummary>())
        XCTAssertTrue(summaries.allSatisfy { $0.isDirty })
    }
}
