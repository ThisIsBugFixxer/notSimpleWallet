import SwiftUI

/// Embedded transaction details for the wide Transactions split view.
struct TransactionDetailPanel: View {
    let transactionID: UUID
    let onClose: () -> Void

    var body: some View {
        TransactionDetailContent(
            transactionID: transactionID,
            onDeleted: onClose
        ) { snapshot, category, form in
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Transaction Details")
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text(
                            snapshot.note.isEmpty
                                ? (category?.name ?? snapshot.category.rawValue)
                                : snapshot.note
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 8)

                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close transaction details")

                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Divider()

                form
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(.background)
    }
}
