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

    private var title: String {
        transaction.note.isEmpty
            ? (category?.name ?? transaction.category.rawValue)
            : transaction.note
    }

    private var subtitle: String {
        "\(category?.name ?? transaction.category.rawValue) · " +
        transaction.date.formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if let category {
                CategoryIconView(category: category, size: 30)
                    .fixedSize()
            } else {
                Image(systemName: isExpense ? "arrow.down.left" : "arrow.up.right")
                    .font(.body)
                    .foregroundStyle(isExpense ? Color.secondary : Color.green)
                    .frame(width: 30, height: 30)
                    .background((isExpense ? Color.secondary : Color.green).opacity(0.1), in: Circle())
                    .fixedSize()
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if transaction.origin == .recurring {
                    Text("Recurring")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)

            Text(formattedAmount)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isExpense ? Color.primary : Color.green)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
