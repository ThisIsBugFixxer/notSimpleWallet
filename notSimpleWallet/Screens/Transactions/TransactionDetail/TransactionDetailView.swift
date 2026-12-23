import SwiftUI

/// Transaction details presented as a sheet in the single-column layout.
struct TransactionDetailView: View {
    let transactionID: UUID

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TransactionDetailContent(
            transactionID: transactionID,
            onDeleted: { dismiss() }
        ) { _, _, form in
            form
        }
        .navigationTitle("Transaction")
    }
}
