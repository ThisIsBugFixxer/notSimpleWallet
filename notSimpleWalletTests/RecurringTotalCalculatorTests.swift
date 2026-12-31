import XCTest
@testable import notSimpleWallet

final class RecurringTotalCalculatorTests: XCTestCase {

    private let calendar = TestSupport.utc
    private let now = TestSupport.noon(2026, 12, 15)

    private func total(
        _ mode: TransactionPeriodMode,
        wallet: Wallet,
        transactions: [WalletTransaction] = [],
        rules: [RecurringTransaction] = []
    ) -> Decimal {
        RecurringTotalCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            rules: rules,
            categories: [],
            mode: mode,
            anchorDate: now,
            now: now,
            calendar: calendar
        ).expenseTotal
    }

    private func rule(_ frequency: Frequency, wallet: Wallet, generated: Date) -> RecurringTransaction {
        let rule = RecurringTransaction(
            amount: -10,
            date: generated,
            category: .other,
            walletID: wallet.id,
            frequency: frequency
        )
        rule.lastGeneratedDate = generated
        return rule
    }

    func testDailyRuleCountsTheRestOfTheMonth() {
        let wallet = TestSupport.wallet()
        let daily = rule(.daily, wallet: wallet, generated: now)

        // 16 to 31 December are still to come.
        XCTAssertEqual(total(.monthly, wallet: wallet, rules: [daily]), 160)
    }

    func testAddedPaymentIsNotCountedTwice() {
        let wallet = TestSupport.wallet()
        let monthly = rule(.monthly, wallet: wallet, generated: now)
        let payment = TestSupport.transaction(-10, on: now, wallet: wallet)
        payment.origin = .recurring

        XCTAssertEqual(total(.monthly, wallet: wallet, transactions: [payment], rules: [monthly]), 10)
    }

    func testNormalSpendingLeavesOutRecurring() {
        let wallet = TestSupport.wallet()
        let recurring = TestSupport.transaction(-100, on: now, wallet: wallet)
        recurring.origin = .recurring

        let spending = BudgetScreenCalculator.normalNetSpending(
            wallet: wallet,
            transactions: [
                recurring,
                TestSupport.transaction(-30, on: now, wallet: wallet),
                TestSupport.transaction(5, on: now, wallet: wallet)
            ],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(spending, 25)
    }
}
