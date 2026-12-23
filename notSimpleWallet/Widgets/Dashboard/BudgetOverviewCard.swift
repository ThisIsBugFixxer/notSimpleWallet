import SwiftUI

/// Remaining budget, usage bar and budget / expense / income totals.
struct BudgetOverviewCard: View {

    let periodLabel: String
    let currencyCode: String
    let budgetAmount: Decimal
    let totalExpenses: Decimal
    let totalIncome: Decimal
    let remainingBudget: Decimal
    let usageRatio: Double
    let usagePercentage: Int

    var body: some View {

        VStack(alignment: .leading, spacing: 20) {

            HStack {

                Text("Budget Overview")
                    .font(.headline)

                Spacer()

                Text(periodLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 5) {

                Text("Remaining budget")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(MoneyFormatter.wholeAmount(remainingBudget, currencyCode: currencyCode))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        remainingBudget >= 0 ? Color.green : Color.red
                    )
                    .contentTransition(.numericText())
            }

            VStack(alignment: .leading, spacing: 8) {

                HStack {

                    Text("Net budget used")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("\(usagePercentage)%")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                }

                ProgressView(
                    value: min(max(usageRatio, 0), 1)
                )
                .tint(remainingBudget >= 0 ? .green : .red)
            }

            Divider()

            HStack(alignment: .top, spacing: 8) {
                BudgetMetricView(title: "Total budget", amount: budgetAmount, color: .primary, currencyCode: currencyCode)
                BudgetMetricView(title: "Expenses", amount: totalExpenses, color: .primary, currencyCode: currencyCode)
                BudgetMetricView(title: "Income", amount: totalIncome, color: .green, currencyCode: currencyCode)
            }
        }
        .dashboardCard(minHeight: 290, alignment: .topLeading)
    }
}
