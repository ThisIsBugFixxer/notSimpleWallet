import Foundation

nonisolated enum MoneyFormatter {

    /// Reads an amount typed by the user, using their decimal separator.
    /// Returns nil for anything else, rather than reading only the start of it.
    static func amount(from text: String, locale: Locale = .current) -> Decimal? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.components(separatedBy: locale.decimalSeparator ?? ".")
        let digits = parts.joined()

        guard parts.count <= 2,
              !digits.isEmpty,
              digits.allSatisfy({ ("0"..."9").contains($0) }) else {
            return nil
        }

        return Decimal(string: trimmed, locale: locale)
    }

    /// The text to prefill an amount field with, readable by `amount(from:)`.
    static func editingText(for amount: Decimal, locale: Locale = .current) -> String {
        NSDecimalNumber(decimal: amount).description(withLocale: locale)
    }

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

    /// Formats a signed whole amount as "+£1" or "−£1", for transaction rows.
    static func signedWholeAmount(_ amount: Decimal, currencyCode: String) -> String {
        let sign = amount > 0 ? "+" : "−"
        return sign + wholeAmount(abs(amount), currencyCode: currencyCode)
    }

    /// Formats a signed amount as "+£1.00" or "-£1.00".
    static func signedAmount(_ amount: Decimal, currencyCode: String) -> String {
        let isExpense = amount < 0
        let absolute = isExpense ? -amount : amount
        let formatted = fullAmount(absolute, currencyCode: currencyCode)
        return isExpense ? "-\(formatted)" : "+\(formatted)"
    }
}
