import SwiftUI
import WidgetKit

struct WalletWidgetView: View {

    let entry: WalletEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        WalletWidgetContainer(entry: entry) { snapshot in
            if snapshot.budgetAmount <= 0 {
                WidgetMessage("No budget set")
            } else {
                figures(snapshot)
            }
        }
    }

    @ViewBuilder
    private func figures(_ snapshot: WidgetSnapshot) -> some View {
        let isOver = snapshot.remainingBudget < 0

        HStack(alignment: .top) {
            amount(
                abs(snapshot.remainingBudget),
                caption: isOver ? "over budget" : "left",
                currencyCode: snapshot.currencyCode
            )

            // The small widget only has room for what is left.
            if family != .systemSmall {
                Spacer()

                amount(
                    snapshot.usedAmount,
                    caption: "used",
                    currencyCode: snapshot.currencyCode,
                    alignment: .trailing
                )
            }
        }

        ProgressView(value: snapshot.usedFraction)
            .tint(isOver ? .red : .green)
    }

    private func amount(
        _ value: Decimal,
        caption: String,
        currencyCode: String,
        alignment: HorizontalAlignment = .leading
    ) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(MoneyFormatter.wholeAmount(value, currencyCode: currencyCode))
                .font(.system(.title, design: .rounded, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .privacySensitive()

            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct add_transaction: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "add_transaction", provider: WalletProvider()) { entry in
            WalletWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Amount Left")
        .description("See what is left of your budget and add a transaction.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#Preview("Large", as: .systemLarge) {
    add_transaction()
} timeline: {
    WalletEntry(date: .now, snapshot: .sample)
}

#Preview("Medium", as: .systemMedium) {
    add_transaction()
} timeline: {
    WalletEntry(date: .now, snapshot: .sample)
}

#Preview("Small", as: .systemSmall) {
    add_transaction()
} timeline: {
    WalletEntry(date: .now, snapshot: .sample)
    WalletEntry(date: .now, snapshot: nil)
}
