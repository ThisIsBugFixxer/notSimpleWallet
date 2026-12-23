import SwiftUI
import SwiftData

/// Loads one transaction by ID and handles editing and deleting it. The sheet
/// and the split-view panel share this and only decide how to lay it out.
struct TransactionDetailContent<Layout: View>: View {
    let transactionID: UUID
    /// Called after the user deletes the transaction.
    let onDeleted: () -> Void
    @ViewBuilder let layout: (TransactionSnapshot, TransactionCategory?, TransactionDetailsForm) -> Layout

    @Environment(AppDependencies.self) private var dependencies
    @Query private var transactions: [WalletTransaction]
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    /// Keeps the details on screen while the view closes after a delete.
    @State private var deletedSnapshot: TransactionSnapshot?
    @State private var transactionToEdit: WalletTransaction?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    private var snapshot: TransactionSnapshot? {
        transactions.first(where: { $0.id == transactionID }).map(TransactionSnapshot.init)
            ?? deletedSnapshot
    }

    var body: some View {
        Group {
            if let snapshot {
                let category = TransactionCategoryResolver.matchingCategory(
                    categoryID: snapshot.categoryID,
                    legacyName: snapshot.category.rawValue,
                    categories: categories
                )
                let wallet = wallets.first(where: { $0.id == snapshot.walletID })

                layout(snapshot, category, TransactionDetailsForm(
                    transaction: snapshot,
                    category: category,
                    walletName: wallet?.name ?? "Unknown",
                    currencyCode: wallet?.currencyCode.rawValue ?? "GBP",
                    onEdit: openEdit,
                    onDelete: { showDeleteConfirmation = true }
                ))
            } else {
                ContentUnavailableView(
                    "Transaction Unavailable",
                    systemImage: "exclamationmark.circle",
                    description: Text("This transaction may have been deleted.")
                )
            }
        }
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
            show(error)
        }
    }

    private func deleteTransaction() {
        deletedSnapshot = snapshot
        do {
            try dependencies.transactionManager.deleteTransaction(id: transactionID)
            onDeleted()
        } catch {
            deletedSnapshot = nil
            show(error)
        }
    }

    private func show(_ error: Error) {
        errorMessage = error.localizedDescription
        showError = true
    }
}
