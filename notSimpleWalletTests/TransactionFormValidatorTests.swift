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
            category: category,
            locale: Locale(identifier: "en_GB")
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

    func testAmountUsesTheLocalesDecimalSeparator() throws {
        let german = Locale(identifier: "de_DE")

        XCTAssertEqual(MoneyFormatter.amount(from: "12,50", locale: german), Decimal(string: "12.5"))
        XCTAssertNil(MoneyFormatter.amount(from: "12.50", locale: german))
        XCTAssertNil(MoneyFormatter.amount(from: "1,000", locale: Locale(identifier: "en_GB")))

        let text = MoneyFormatter.editingText(for: Decimal(string: "1234.5")!, locale: german)
        XCTAssertEqual(text, "1234,5")
    }

    func testRejectsMissingOrUnknownWallet() {
        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: nil,
                wallets: [wallet],
                category: category,
                locale: Locale(identifier: "en_GB")
            )
        ) { error in
            XCTAssertEqual(error.localizedDescription, "Please select a valid wallet.")
        }

        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: UUID(),
                wallets: [wallet],
                category: category,
                locale: Locale(identifier: "en_GB")
            )
        )
    }

    func testRejectsMissingCategory() {
        XCTAssertThrowsError(
            try TransactionFormValidator.validate(
                amountText: "5",
                selectedWalletID: wallet.id,
                wallets: [wallet],
                category: nil,
                locale: Locale(identifier: "en_GB")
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
                category: nil,
                locale: Locale(identifier: "en_GB")
            )
        ) { error in
            XCTAssertEqual(
                error.localizedDescription,
                "Enter a valid positive amount."
            )
        }
    }
}
