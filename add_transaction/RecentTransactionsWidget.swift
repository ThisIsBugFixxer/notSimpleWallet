import SwiftUI
import WidgetKit

/// The latest transactions of the current period.
struct RecentTransactionsView: View {

    let entry: WalletEntry

    var body: some View {
        WalletWidgetContainer(entry: entry, title: "Recent") { snapshot in
            if snapshot.recentTransactions.isEmpty {
                WidgetMessage("No transactions in this period.")
                Spacer(minLength: 0)
            } else {
                VStack(spacing: 8) {
                    ForEach(snapshot.recentTransactions) { transaction in
                        row(transaction, currencyCode: snapshot.currencyCode)

                        if transaction.id != snapshot.recentTransactions.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.top, 8)

                Spacer(minLength: 0)
            }
        }
    }

    private func row(_ transaction: WidgetSnapshot.Transaction, currencyCode: String) -> some View {
        let isIncome = transaction.amount > 0

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)

                Text("\(transaction.categoryName) · \(transaction.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .privacySensitive()

            Spacer()

            Text((isIncome ? "+" : "−") + MoneyFormatter.wholeAmount(abs(transaction.amount), currencyCode: currencyCode))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isIncome ? Color.green : Color.primary)
                .monospacedDigit()
                .privacySensitive()
        }
    }
}

struct RecentTransactionsWidget: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "recent_transactions", provider: WalletProvider()) { entry in
            RecentTransactionsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Recent Transactions")
        .description("See your latest transactions this period.")
        .supportedFamilies([.systemLarge])
    }
}

#Preview(as: .systemLarge) {
    RecentTransactionsWidget()
} timeline: {
    WalletEntry(date: .now, snapshot: .sample)
}
