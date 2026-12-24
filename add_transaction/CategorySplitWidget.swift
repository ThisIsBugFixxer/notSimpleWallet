import Charts
import SwiftUI
import WidgetKit

/// Donut of this period's spending by category.
struct CategorySplitView: View {

    let entry: WalletEntry

    var body: some View {
        WalletWidgetContainer(entry: entry, title: "Spending") { snapshot in
            if snapshot.categories.isEmpty {
                WidgetMessage("No expenses recorded in this period.")
                Spacer(minLength: 0)
            } else {
                chart(snapshot)
                legend(snapshot)
            }
        }
    }

    private func chart(_ snapshot: WidgetSnapshot) -> some View {
        Chart(snapshot.categories) { category in
            SectorMark(
                angle: .value("Spending", NSDecimalNumber(decimal: category.amount).doubleValue),
                innerRadius: .ratio(0.65),
                angularInset: 2
            )
            .foregroundStyle(Color.category(hex: category.colorHex))
        }
        .chartLegend(.hidden)
        .overlay {
            Text(money(snapshot.totalExpenses, snapshot))
                .font(.headline)
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func legend(_ snapshot: WidgetSnapshot) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 4) {
            ForEach(snapshot.categories) { category in
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.category(hex: category.colorHex))
                        .frame(width: 8, height: 8)

                    Text(category.name)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    Text(money(category.amount, snapshot))
                        .monospacedDigit()
                        .privacySensitive()
                }
                .font(.caption)
            }
        }
    }

    private func money(_ amount: Decimal, _ snapshot: WidgetSnapshot) -> String {
        MoneyFormatter.wholeAmount(amount, currencyCode: snapshot.currencyCode)
    }
}

struct CategorySplitWidget: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "category_split", provider: WalletProvider()) { entry in
            CategorySplitView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Spending by Category")
        .description("See how this period's spending is split.")
        .supportedFamilies([.systemLarge])
    }
}

#Preview(as: .systemLarge) {
    CategorySplitWidget()
} timeline: {
    WalletEntry(date: .now, snapshot: .sample)
}
