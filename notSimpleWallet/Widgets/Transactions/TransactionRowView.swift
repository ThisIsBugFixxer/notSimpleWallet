import SwiftUI

/// One transaction line: direction icon, title, category/date and signed amount.
struct TransactionRowView: View {

    let transaction: TransactionSnapshot
    let categoryName: String
    let currencyCode: String

    var body: some View {

        let isIncome = transaction.amount > 0

        let absoluteAmount = isIncome
            ? transaction.amount
            : -transaction.amount

        let transactionTitle = transaction.note.isEmpty
            ? categoryName
            : transaction.note

        HStack(spacing: 14) {

            Image(
                systemName: isIncome
                    ? "arrow.down.left"
                    : "arrow.up.right"
            )
            .font(.headline)
            .foregroundStyle(
                isIncome ? Color.green : Color.primary
            )
            .frame(width: 42, height: 42)
            .background(
                Color.secondary.opacity(0.09),
                in: RoundedRectangle(cornerRadius: 12)
            )

            VStack(alignment: .leading, spacing: 4) {

                Text(transactionTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                HStack(spacing: 6) {

                    Text(categoryName)

                    if transaction.origin == .recurring {
                        Text("· Recurring")
                    }

                    Text("·")

                    Text(
                        transaction.date.formatted(
                            date: .abbreviated,
                            time: .omitted
                        )
                    )
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(
                "\(isIncome ? "+" : "−")\(MoneyFormatter.wholeAmount(absoluteAmount, currencyCode: currencyCode))"
            )
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundStyle(
                isIncome ? Color.green : Color.primary
            )
            .monospacedDigit()
        }
        .padding(.vertical, 5)
    }
}
