import SwiftUI

/// The latest transactions of the current period.
struct RecentTransactionsCard: View {

    let transactions: [WalletTransaction]
    let categories: [TransactionCategory]
    let currencyCode: String

    var body: some View {

        // Snapshots keep rows safe if a transaction is deleted while on screen.
        let rows = transactions.map(TransactionSnapshot.init)

        VStack(alignment: .leading, spacing: 16) {

            HStack {

                Text("Recent Transactions")
                    .font(.headline)

                Spacer()

                Text("Current period")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if rows.isEmpty {

                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "tray",
                    description: Text(
                        "Your transactions will appear here."
                    )
                )
                .frame(minHeight: 160)

            } else {

                ForEach(rows) { transaction in

                    TransactionRowView(
                        transaction: transaction,
                        categoryName: DashboardCalculator.categoryName(
                            for: transaction,
                            categories: categories
                        ),
                        currencyCode: currencyCode
                    )

                    if transaction.id != rows.last?.id {

                        Divider()
                    }
                }
            }
        }
        .dashboardCard()
    }
}
