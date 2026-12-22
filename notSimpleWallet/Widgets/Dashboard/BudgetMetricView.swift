import SwiftUI

/// A small labelled amount, e.g. "Expenses" with its total.
struct BudgetMetricView: View {

    let title: String
    let amount: Decimal
    let color: Color
    let currencyCode: String

    var body: some View {

        VStack(alignment: .leading, spacing: 5) {

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(MoneyFormatter.wholeAmount(amount, currencyCode: currencyCode))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
