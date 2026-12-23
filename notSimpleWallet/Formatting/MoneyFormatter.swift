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

    /// Formats an amount in the given currency with its normal decimal places.
    static func fullAmount(_ amount: Decimal, currencyCode: String) -> String {
        amount.formatted(
            .currency(code: currencyCode)
        )
    }

    /// Formats a signed amount as "+£1.00" or "-£1.00".
    static func signedAmount(_ amount: Decimal, currencyCode: String) -> String {
        let isExpense = amount < 0
        let absolute = isExpense ? -amount : amount
        let formatted = fullAmount(absolute, currencyCode: currencyCode)
        return isExpense ? "-\(formatted)" : "+\(formatted)"
    }
}
