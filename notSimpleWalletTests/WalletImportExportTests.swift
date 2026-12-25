import XCTest
import SwiftData
@testable import notSimpleWallet

@MainActor
final class WalletImportExportTests: XCTestCase {

    private let header = ["ID", "Date", "Type", "Category", "Amount", "Currency", "Note", "Date Added"]

    private func rows(_ lines: [[String]]) throws -> [WalletImportCalculator.Row] {
        try WalletImportCalculator.rows(
            from: SpreadsheetTable(rows: [header] + lines),
            currencyCode: "GBP",
            calendar: TestSupport.utc
        )
    }

    func testExportedFilesImportBackUnchanged() throws {
        let wallet = TestSupport.wallet()
        let transaction = TestSupport.transaction(
            -12.3, on: TestSupport.noon(2026, 3, 5), wallet: wallet
        )
        transaction.note = "=Lunch, \"deli\" & <more>"

        let sheets = WalletExportCalculator.sheets(
            wallet: WalletSnapshot(wallet),
            transactions: [TransactionSnapshot(transaction)],
            categories: [TestSupport.category("Other", permanent: true)],
            calendar: TestSupport.utc
        )
        let workbook = try XLSXReader.table(
            from: XLSXWriter.data(for: sheets, calendar: TestSupport.utc),
            preferredSheet: "Transactions"
        )
        let csv = SpreadsheetTable(rows: CSVFormat.rows(
            from: String(decoding: CSVFormat.data(for: sheets[0], calendar: TestSupport.utc), as: UTF8.self)
        ))

        for table in [workbook, csv] {
            let row = try XCTUnwrap(WalletImportCalculator.rows(
                from: table, currencyCode: "GBP", calendar: TestSupport.utc
            ).first)
            XCTAssertEqual(row.id, transaction.id)
            XCTAssertEqual(row.amount, Decimal(string: "12.3"))
            XCTAssertEqual(row.direction, .expense)
            XCTAssertEqual(row.date, TestSupport.noon(2026, 3, 5))
            XCTAssertEqual(row.note, transaction.note)
        }
    }

    func testMissingColumnsAreNamed() {
        XCTAssertThrowsError(try WalletImportCalculator.rows(
            from: SpreadsheetTable(rows: [["Date", "Note"]]), currencyCode: "GBP"
        )) { error in
            let problems = (error as? WalletImportCalculator.Invalid)?.problems
            XCTAssertEqual(problems, ["Missing required columns: Type, Category, Amount."])
        }
    }

    func testOneBadRowRejectsTheFile() {
        XCTAssertThrowsError(try rows([
            ["", "2026-01-01", "Expense", "Food", "5", "", "", ""],
            ["", "2026-02-31", "Spend", "", "-5", "EUR", "", ""]
        ])) { error in
            XCTAssertEqual((error as? WalletImportCalculator.Invalid)?.problems.count, 5)
        }
    }

    func testAmountsAndDates() {
        XCTAssertEqual(WalletImportCalculator.amount("12.300000000000001"), Decimal(string: "12.3"))
        XCTAssertNil(WalletImportCalculator.amount("1,000"))
        XCTAssertNil(WalletImportCalculator.amount("1.234"))
        XCTAssertNil(WalletImportCalculator.amount("0"))
        XCTAssertEqual(
            WalletImportCalculator.date("46023", uses1904: false, calendar: TestSupport.utc),
            TestSupport.noon(2026, 1, 1)
        )
    }

    func testImportingTwiceAddsOnce() throws {
        let dependencies = try AppDependencies(inMemory: true)
        let wallet = try dependencies.walletManager.createWallet(name: "Home", currencyCode: .gbp)
        let parsed = try rows([
            [UUID().uuidString, "2026-01-01", "Income", "Gifts", "50", "GBP", "", ""]
        ])

        for expected in [1, 0] {
            let context = dependencies.modelContainer.mainContext
            let plan = WalletImportCalculator.plan(
                rows: parsed,
                walletID: wallet.id,
                existing: try context.fetch(FetchDescriptor<WalletTransaction>())
                    .map(TransactionSnapshot.init),
                categoryNames: try context.fetch(FetchDescriptor<TransactionCategory>()).map(\.name)
            )
            XCTAssertEqual(plan.additions.count, expected)
            try dependencies.transactionManager.importTransactions(plan, into: wallet.id)
        }
    }
}
