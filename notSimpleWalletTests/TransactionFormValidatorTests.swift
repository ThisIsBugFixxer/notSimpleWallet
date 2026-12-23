import XCTest
@testable import notSimpleWallet

final class TransactionFormValidatorTests: XCTestCase {

    private let wallet = TestSupport.wallet()
    private let category = TestSupport.category("Food")

    private func validate(amount: String) throws -> ValidatedTransactionInput {
        try TransactionFormValidator.validate(
            amountText: amount,
            selectedWalletID: wallet.id,
            wallets: [wallet],
            category: category
        )
    }

    func testValidInput() throws {
        let input = try validate(amount: "12.50")

        XCTAssertEqual(input.amount, Decimal(string: "12.5"))
        XCTAssertEqual(input.walletID, wallet.id)
        XCTAssertEqual(input.category.id, category.id)
    }

    func testRejectsInvalidAmounts() {
        for text in ["", "abc", "0", "-5"] {
            XCTAssertThrowsError(try validate(amount: text), text) { error in
                XCTAssertEqual(
                    error.localizedDescription,
                    "Enter a valid positive amount."
                )
            }
        }
    }

    func testRejectsMissingOrUnknownWallet() {
        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: nil,
                wallets: [wallet],
                category: category
            )
        ) { error in
            XCTAssertEqual(error.localizedDescription, "Please select a valid wallet.")
        }

        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: UUID(),
                wallets: [wallet],
                category: category
            )
        )
    }

    func testRejectsMissingCategory() {
        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: wallet.id,
                wallets: [wallet],
                category: nil
            )
        ) { error in
            XCTAssertEqual(error.localizedDescription, "Please choose a category.")
        }
    }

    func testAmountIsCheckedBeforeWallet() {
        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "",
                selectedWalletID: nil,
                wallets: [],
                category: nil
            )
        ) { error in
            XCTAssertEqual(
                error.localizedDescription,
                "Enter a valid positive amount."
            )
        }
    }
}
