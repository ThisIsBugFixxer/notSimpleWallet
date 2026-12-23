import SwiftUI

/// A titled amount with an icon, used in the Budgets screen grid.
struct BudgetMetricCard: View {

    let title: String
    let amount: Decimal
    let icon: String
    let color: Color
    let currencyCode: String

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(MoneyFormatter.fullAmount(amount, currencyCode: currencyCode))
                .font(.title2)
                .fontWeight(.bold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 125, alignment: .leading)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }
}
