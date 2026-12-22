import SwiftUI

/// The latest transactions of the current period.
struct RecentTransactionsCard: View {

    let transactions: [WalletTransaction]
    let categories: [TransactionCategory]
    let currencyCode: String

    var body: some View {

        VStack(alignment: .leading, spacing: 16) {

            HStack {

                Text("Recent Transactions")
                    .font(.headline)

                Spacer()

                Text("Current period")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if transactions.isEmpty {

                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "tray",
                    description: Text(
                        "Your transactions will appear here."
                    )
                )
                .frame(minHeight: 160)

            } else {

                ForEach(transactions, id: \.id) { transaction in

                    TransactionRowView(
                        transaction: transaction,
                        categoryName: DashboardCalculator.categoryName(
                            for: transaction,
                            categories: categories
                        ),
                        currencyCode: currencyCode
                    )

                    if transaction.id != transactions.last?.id {

                        Divider()
                    }
                }
            }
        }
        .dashboardCard()
    }
}
