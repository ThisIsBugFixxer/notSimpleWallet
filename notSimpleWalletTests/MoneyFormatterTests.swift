import XCTest
@testable import notSimpleWallet

final class MoneyFormatterTests: XCTestCase {

    func testWholeAmountRoundsToWholeUnits() {
        let text = MoneyFormatter.wholeAmount(Decimal(string: "10.60")!, currencyCode: "GBP")

        XCTAssertTrue(text.contains("11"), text)
        XCTAssertFalse(text.contains("10.6"), text)
        XCTAssertFalse(text.contains("."), text)
    }

    func testWholeAmountZero() {
        let text = MoneyFormatter.wholeAmount(.zero, currencyCode: "GBP")

        XCTAssertTrue(text.contains("0"), text)
    }

    func testFullAmountKeepsDecimals() {
        let text = MoneyFormatter.fullAmount(Decimal(string: "10.5")!, currencyCode: "GBP")

        XCTAssertTrue(text.contains("10"), text)
        XCTAssertTrue(text.contains("50"), text)
    }

    func testSignedAmountPrefix() {
        XCTAssertTrue(
            MoneyFormatter.signedAmount(-5, currencyCode: "GBP").hasPrefix("-")
        )
        XCTAssertTrue(
            MoneyFormatter.signedAmount(5, currencyCode: "GBP").hasPrefix("+")
        )
    }
}
