import SwiftUI
import WidgetKit

/// The parts every widget shares: the header with the plus, the tap target and
/// the messages shown when there is nothing current to display.
struct WalletWidgetContainer<Content: View>: View {

    let entry: WalletEntry
    var title: String?
    @ViewBuilder let content: (WidgetSnapshot) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title ?? entry.snapshot?.walletName ?? "Wallet")
                        .font(.headline)
                        .lineLimit(1)

                    if title != nil, let name = entry.snapshot?.walletName {
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Image(systemName: "plus.circle.fill")
                    .font(.title)
                    .foregroundStyle(.blue)
                    .accessibilityLabel("Add Transaction")
            }

            Spacer(minLength: 0)

            if let snapshot = entry.snapshot {
                if entry.date >= snapshot.periodEndExclusive {
                    WidgetMessage("New period. Open the app to refresh.")
                } else {
                    content(snapshot)
                }
            } else {
                WidgetMessage("Open the app to set up a wallet.")
            }
        }
        .widgetURL(AddTransactionLink.url(walletID: entry.snapshot?.walletID))
    }
}

struct WidgetMessage: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}
