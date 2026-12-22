import Foundation

enum MoneyFormatter {

    /// Rounds to a whole amount and formats it in the given currency.
    static func wholeAmount(_ amount: Decimal, currencyCode: String) -> String {

        var sourceAmount = amount
        var roundedAmount = Decimal.zero
        NSDecimalRound(&roundedAmount, &sourceAmount, 0, .plain)

        return roundedAmount.formatted(
            .currency(code: currencyCode)
                .precision(.fractionLength(0))
        )
    }
}
