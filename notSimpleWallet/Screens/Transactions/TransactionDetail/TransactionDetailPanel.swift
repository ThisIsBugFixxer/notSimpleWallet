import SwiftUI
import SwiftData

/// Embedded transaction details for the wide Transactions split view.
/// It keeps only the selected identifier and observes the record through SwiftData.
struct TransactionDetailPanel: View {
    let transactionID: UUID
    let onClose: () -> Void

    @Environment(AppDependencies.self) private var dependencies
    @Query(sort: \WalletTransaction.date, order: .reverse) private var transactions: [WalletTransaction]
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    @State private var transactionToEdit: WalletTransaction?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    private var snapshot: TransactionSnapshot? {
        transactions.first(where: { $0.id == transactionID }).map(TransactionSnapshot.init)
    }

    private var category: TransactionCategory? {
        guard let snapshot else { return nil }
        return TransactionCategoryResolver.matchingCategory(
            categoryID: snapshot.categoryID,
            legacyName: snapshot.category.rawValue,
            categories: categories
        )
    }

    private var wallet: Wallet? {
        guard let snapshot else { return nil }
        return wallets.first(where: { $0.id == snapshot.walletID })
    }

    var body: some View {
        Group {
            if let snapshot {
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

                    TransactionDetailsForm(
                        transaction: snapshot,
                        category: category,
                        walletName: wallet?.name ?? "Unknown",
                        currencyCode: wallet?.currencyCode.rawValue ?? "GBP",
                        onEdit: openEdit,
                        onDelete: { showDeleteConfirmation = true }
                    )
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            } else {
                ContentUnavailableView(
                    "Transaction Unavailable",
                    systemImage: "exclamationmark.circle",
                    description: Text("This transaction may have been deleted.")
                )
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(.background)
        .sheet(item: $transactionToEdit) { transaction in
            NavigationStack {
                AddEditTransactionView(transaction: transaction)
            }
        }
        .confirmationDialog(
            "Delete Transaction?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteTransaction() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This transaction will be permanently deleted.")
        }
        .alert("Transaction Error", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private func openEdit() {
        do {
            guard let transaction = try dependencies.transactionManager.fetchTransaction(id: transactionID) else {
                throw TransactionManagerError.transactionNotFound
            }
            transactionToEdit = transaction
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func deleteTransaction() {
        do {
            guard let transaction = try dependencies.transactionManager.fetchTransaction(id: transactionID) else {
                throw TransactionManagerError.transactionNotFound
            }
            try dependencies.transactionManager.deleteTransaction(transaction)
            onClose()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
