import SwiftUI
import Charts

/// Donut chart, category legend and total spending.
struct SpendingBreakdownCard: View {

    let categoryTotals: [CategoryTotal]
    let totalExpenses: Decimal
    let currencyCode: String
    let donutDiameter: CGFloat

    private func money(_ amount: Decimal) -> String {
        MoneyFormatter.wholeAmount(amount, currencyCode: currencyCode)
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 18) {

            Text("Spending Breakdown")
                .font(.headline)

            HStack(alignment: .center, spacing: donutDiameter < 140 ? 12 : 20) {

                // Donut Chart
                ZStack {

                    if categoryTotals.isEmpty {

                        Circle()
                            .stroke(
                                Color.secondary.opacity(0.15),
                                lineWidth: max(16, donutDiameter * 0.15)
                            )
                            .frame(width: donutDiameter, height: donutDiameter)

                        VStack(spacing: 3) {

                            Text(money(.zero))
                                .font(.headline)

                            Text("Spent")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                    } else {

                        Chart {

                            ForEach(categoryTotals) { item in

                                SectorMark(
                                    angle: .value(
                                        "Spending",
                                        item.doubleAmount
                                    ),
                                    innerRadius: .ratio(0.65),
                                    angularInset: 2
                                )
                                .foregroundStyle(
                                    item.category.displayColor
                                )
                            }
                        }
                        .chartLegend(.hidden)
                        .frame(width: donutDiameter, height: donutDiameter)
                    }
                }

                // Category Legend
                VStack(alignment: .leading, spacing: 12) {

                    if categoryTotals.isEmpty {

                        Text("No expenses recorded in this period.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                    } else {

                        ForEach(categoryTotals) { item in

                            HStack(spacing: 8) {

                                Circle()
                                    .fill(
                                        item.category.displayColor
                                    )
                                    .frame(width: 9, height: 9)

                                Text(item.category.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .layoutPriority(1)

                                Spacer(minLength: 4)

                                Text(money(item.amount))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }

            Divider()

            HStack {

                Text("Total spending")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(money(totalExpenses))
                    .font(.title3)
                    .fontWeight(.bold)
            }
        }
        .dashboardCard(minHeight: 290, alignment: .topLeading)
    }
}
