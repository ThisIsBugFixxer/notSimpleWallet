import SwiftUI

/// Large remaining-budget amount with a usage bar.
struct RemainingBudgetCard: View {

    let currencyCode: String
    let remainingBudget: Decimal
    let budgetAmount: Decimal
    let usageRatio: Double
    let usagePercentage: Int

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Remaining Budget")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(MoneyFormatter.fullAmount(remainingBudget, currencyCode: currencyCode))
                .font(.system(
                    size: 40,
                    weight: .bold,
                    design: .rounded
                ))
                .foregroundStyle(
                    remainingBudget >= 0 ? Color.green : Color.red
                )

            ProgressView(
                value: min(max(usageRatio, 0), 1)
            )
            .tint(remainingBudget >= 0 ? .green : .red)

            HStack {

                Text("\(usagePercentage)% used")

                Spacer()

                Text("Budget: \(MoneyFormatter.fullAmount(budgetAmount, currencyCode: currencyCode))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 24)
        )
    }
}
