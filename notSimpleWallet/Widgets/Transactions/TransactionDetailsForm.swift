import SwiftUI

/// Read-only details of one transaction with Edit and Delete actions.
struct TransactionDetailsForm: View {

    let transaction: TransactionSnapshot
    let category: TransactionCategory?
    let walletName: String
    let currencyCode: String
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Form {
            Section("Transaction Details") {
                LabeledContent("Amount") {
                    Text(
                        MoneyFormatter.signedAmount(
                            transaction.amount,
                            currencyCode: currencyCode
                        )
                    )
                    .fontWeight(.semibold)
                }

                LabeledContent("Category") {
                    HStack(spacing: 8) {
                        if let category {
                            CategoryIconView(category: category, size: 24)
                            Text(category.name)
                        } else {
                            Text(transaction.category.rawValue)
                        }
                    }
                }

                LabeledContent("Date") {
                    Text(transaction.date.formatted(date: .long, time: .omitted))
                }

                LabeledContent(
                    "Wallet",
                    value: walletName
                )

                LabeledContent(
                    "Origin",
                    value: transaction.origin == .manual ? "Manual" : "Recurring"
                )
            }

            if !transaction.note.isEmpty {
                Section("Note") {
                    Text(transaction.note)
                }
            }

            Section("Actions") {
                Button {
                    onEdit()
                } label: {
                    Label("Edit Transaction", systemImage: "pencil")
                }

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete Transaction", systemImage: "trash")
                }
            }
        }
    }
}
