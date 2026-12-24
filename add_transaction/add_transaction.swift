import SwiftUI
import WidgetKit

struct WalletEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct WalletProvider: TimelineProvider {

    func placeholder(in context: Context) -> WalletEntry {
        WalletEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (WalletEntry) -> Void) {
        let stored = WidgetSnapshotStore.load()
        let snapshot = context.isPreview ? stored ?? .sample : stored
        completion(WalletEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WalletEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load()
        var entries = [WalletEntry(date: now, snapshot: snapshot)]

        // Redraw when the period ends, so old figures are not shown as current.
        if let snapshot, snapshot.periodEndExclusive > now {
            entries.append(WalletEntry(date: snapshot.periodEndExclusive, snapshot: snapshot))
        }

        // The app reloads the timeline whenever the figures change.
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct WalletWidgetView: View {

    let entry: WalletEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {

            HStack(alignment: .top) {
                Text(entry.snapshot?.walletName ?? "Wallet")
                    .font(.headline)
                    .lineLimit(1)

                Spacer()

                Image(systemName: "plus.circle.fill")
                    .font(.title)
                    .foregroundStyle(.blue)
                    .accessibilityLabel("Add Transaction")
            }

            Spacer(minLength: 0)

            content
        }
        .widgetURL(AddTransactionLink.url(walletID: entry.snapshot?.walletID))
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = entry.snapshot {
            if entry.date >= snapshot.periodEndExclusive {
                message("New period. Open the app to refresh.")
            } else if snapshot.budgetAmount <= 0 {
                message("No budget set")
            } else {
                figures(snapshot)
            }
        } else {
            message("Open the app to set up a wallet.")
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

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}

struct add_transaction: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshotStore.widgetKind, provider: WalletProvider()) { entry in
            WalletWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Amount Left")
        .description("See what is left of your budget and add a transaction.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

extension WidgetSnapshot {
    /// Example figures for the widget gallery.
    static var sample: WidgetSnapshot {
        WidgetSnapshot(
            walletID: UUID(),
            walletName: "Everyday",
            currencyCode: "GBP",
            budgetAmount: 1000,
            remainingBudget: 420,
            periodEndExclusive: .distantFuture
        )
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
