import SwiftUI

/// One line of the transaction history list.
struct TransactionHistoryRow: View {
    let transaction: TransactionSnapshot
    let category: TransactionCategory?
    let currencyCode: String

    private var isExpense: Bool { transaction.amount < 0 }

    private var formattedAmount: String {
        MoneyFormatter.signedAmount(transaction.amount, currencyCode: currencyCode)
    }

    var body: some View {
        HStack(spacing: 12) {
            if let category {
                CategoryIconView(category: category, size: 40)
            } else {
                Image(systemName: isExpense ? "arrow.down.left" : "arrow.up.right")
                    .font(.title3)
                    .foregroundStyle(isExpense ? Color.secondary : Color.green)
                    .frame(width: 40, height: 40)
                    .background((isExpense ? Color.secondary : Color.green).opacity(0.1), in: Circle())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(
                    transaction.note.isEmpty
                        ? (category?.name ?? transaction.category.rawValue)
                        : transaction.note
                )
                .font(.headline)

                Text(
                    "\(category?.name ?? transaction.category.rawValue) · " +
                    transaction.date.formatted(date: .abbreviated, time: .omitted)
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if transaction.origin == .recurring {
                    Text("Recurring")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                }
            }

            Spacer()

            Text(formattedAmount)
                .fontWeight(.semibold)
                .foregroundStyle(isExpense ? Color.primary : Color.green)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
