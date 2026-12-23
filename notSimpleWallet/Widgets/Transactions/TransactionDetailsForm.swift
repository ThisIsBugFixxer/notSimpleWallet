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
        GeometryReader { geometry in
            let stacksFields = geometry.size.width < 540

            Form {
                Section("Transaction Details") {
                    detailField("Amount", stacksLabel: stacksFields) {
                        Text(
                            MoneyFormatter.signedAmount(
                                transaction.amount,
                                currencyCode: currencyCode
                            )
                        )
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }

                    detailField("Category", stacksLabel: stacksFields) {
                        HStack(spacing: 8) {
                            if let category {
                                CategoryIconView(category: category, size: 18)
                                Text(category.name)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text(transaction.category.rawValue)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    detailField("Date", stacksLabel: stacksFields) {
                        Text(transaction.date.formatted(date: .long, time: .omitted))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    detailField("Wallet", stacksLabel: stacksFields) {
                        Text(walletName)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    detailField("Origin", stacksLabel: stacksFields) {
                        Text(transaction.origin == .manual ? "Manual" : "Recurring")
                    }
                }

                if !transaction.note.isEmpty {
                    Section("Note") {
                        Text(transaction.note)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
            .font(.subheadline)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
    }

    @ViewBuilder
    private func detailField<Value: View>(
        _ title: String,
        stacksLabel: Bool,
        @ViewBuilder value: () -> Value
    ) -> some View {
        if stacksLabel {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                value()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
        } else {
            LabeledContent(title) {
                value()
            }
        }
    }
}
