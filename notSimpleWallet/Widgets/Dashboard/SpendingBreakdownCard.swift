import SwiftUI
import Charts

/// Donut chart, category legend and total spending.
struct SpendingBreakdownCard: View {

    let categoryTotals: [CategoryTotal]
    let totalExpenses: Decimal
    let currencyCode: String
    let donutDiameter: CGFloat
    /// Optional interaction contract. Callers own selection state; the widget only reports taps.
    var selectedCategoryIDs: Set<UUID> = []
    var onCategoryTap: ((TransactionCategory) -> Void)? = nil
    var totalTitle: String = "Total spending"
    var displayedTotal: Decimal? = nil
    var title: String = "Spending Breakdown"
    var header: AnyView? = nil

    private func money(_ amount: Decimal) -> String {
        MoneyFormatter.wholeAmount(amount, currencyCode: currencyCode)
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 18) {

            Text(title)
                .font(.headline)

            header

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
                                    item.category.displayColor.opacity(
                                        !selectedCategoryIDs.isEmpty &&
                                        !selectedCategoryIDs.contains(item.category.id)
                                            ? 0.28
                                            : 1
                                    )
                                )
                            }
                        }
                        .chartLegend(.hidden)
                        .frame(width: donutDiameter, height: donutDiameter)
                    }
                }

                // Category Legend
                VStack(alignment: .leading, spacing: 8) {
                    if categoryTotals.isEmpty {
                        Text("No expenses recorded in this period.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(categoryTotals) { item in
                            categoryLegendRow(for: item)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }

            Divider()

            HStack {

                Text(totalTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(money(displayedTotal ?? totalExpenses))
                    .font(.title3)
                    .fontWeight(.bold)
            }
        }
        .dashboardCard(minHeight: 290, alignment: .topLeading)
    }

    @ViewBuilder
    private func categoryLegendRow(for item: CategoryTotal) -> some View {
        let isSelected = selectedCategoryIDs.contains(item.category.id)
        let hasSelection = !selectedCategoryIDs.isEmpty

        let row = HStack(spacing: 8) {
            Circle()
                .fill(item.category.displayColor)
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
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            isSelected ? Color.accentColor.opacity(0.12) : Color.clear,
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .opacity(hasSelection && !isSelected ? 0.55 : 1)

        if let onCategoryTap {
            Button {
                onCategoryTap(item.category)
            } label: {
                row
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.category.name), \(money(item.amount))")
            .accessibilityHint(
                isSelected ? "Remove this category selection" : "Select this category"
            )
        } else {
            row
        }
    }
}
