import Foundation
import XCTest
@testable import notSimpleWallet

@MainActor
final class WidgetTests: XCTestCase {

    private let now = TestSupport.noon(2026, 12, 15)

    func testSnapshotUsesDefaultWalletAndCurrentPeriod() throws {
        let other = TestSupport.wallet(budget: 50)
        let wallet = TestSupport.wallet(budget: 1000)
        wallet.isDefault = true

        let snapshot = try XCTUnwrap(WidgetSnapshotCalculator.snapshot(
            wallets: [other, wallet],
            transactions: [
                TestSupport.transaction(-300, on: TestSupport.noon(2026, 12, 10), wallet: wallet),
                TestSupport.transaction(50, on: TestSupport.noon(2026, 12, 11), wallet: wallet),
                TestSupport.transaction(-99, on: TestSupport.noon(2026, 11, 10), wallet: wallet)
            ],
            now: now,
            calendar: TestSupport.utc
        ))

        XCTAssertEqual(snapshot.walletID, wallet.id)
        XCTAssertEqual(snapshot.remainingBudget, 750)
        XCTAssertEqual(snapshot.usedAmount, 250)
        XCTAssertEqual(snapshot.usedFraction, 0.25, accuracy: 0.0001)
        XCTAssertEqual(
            snapshot.periodEndExclusive,
            TestSupport.utc.startOfDay(for: TestSupport.noon(2027, 1, 1))
        )
    }

    func testSnapshotCombinesSmallCategoriesAndLimitsRecent() throws {
        let wallet = TestSupport.wallet()
        let categories = (1...8).map { TestSupport.category("Category \($0)") }
        let transactions = categories.enumerated().map { index, category in
            TestSupport.transaction(
                Decimal(-10 * (index + 1)),
                on: TestSupport.noon(2026, 12, index + 1),
                wallet: wallet,
                categoryID: category.id
            )
        }

        let snapshot = try XCTUnwrap(WidgetSnapshotCalculator.snapshot(
            wallets: [wallet],
            transactions: transactions,
            categories: categories,
            now: now,
            calendar: TestSupport.utc
        ))

        XCTAssertEqual(snapshot.categories.count, 6)
        XCTAssertEqual(snapshot.categories.first?.name, "Category 8")
        XCTAssertEqual(snapshot.categories.last?.name, "3 more")
        XCTAssertEqual(snapshot.categories.last?.amount, 60)
        XCTAssertEqual(snapshot.totalExpenses, 360)
        XCTAssertEqual(snapshot.recentTransactions.count, 5)
        XCTAssertEqual(snapshot.recentTransactions.first?.title, "Category 8")
    }

    func testNoWalletsGivesNoSnapshot() {
        XCTAssertNil(WidgetSnapshotCalculator.snapshot(wallets: [], transactions: []))
    }

    func testProgressStaysWithinBounds() throws {
        let wallet = TestSupport.wallet(budget: 100)
        let snapshot = try XCTUnwrap(WidgetSnapshotCalculator.snapshot(
            wallets: [wallet],
            transactions: [TestSupport.transaction(-150, on: now, wallet: wallet)],
            now: now,
            calendar: TestSupport.utc
        ))

        XCTAssertEqual(snapshot.remainingBudget, -50)
        XCTAssertEqual(snapshot.usedAmount, 150)
        XCTAssertEqual(snapshot.usedFraction, 1)
    }

    func testLinkSelectsWalletAndRequestsAddTransaction() throws {
        let wallet = TestSupport.wallet()
        let router = AppRouter()
        router.showSettings = true

        router.open(
            try XCTUnwrap(AddTransactionLink.url(walletID: wallet.id)),
            wallets: [wallet]
        )

        XCTAssertEqual(router.selectedWalletID, wallet.id)
        XCTAssertTrue(router.addTransactionRequested)
        XCTAssertFalse(router.showSettings)
    }

    func testOtherLinksAndEmptyAppAreIgnored() throws {
        let router = AppRouter()

        router.open(try XCTUnwrap(URL(string: "notsimplewallet://other")), wallets: [TestSupport.wallet()])
        router.open(try XCTUnwrap(AddTransactionLink.url(walletID: nil)), wallets: [])

        XCTAssertFalse(router.addTransactionRequested)
    }
}
