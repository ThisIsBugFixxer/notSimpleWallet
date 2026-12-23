import SwiftUI
import SwiftData

// MARK: - Transaction Detail View

struct TransactionDetailView: View {
    let transactionID: UUID
    @Environment(AppDependencies.self) private var dependencies
    private var transactionManager: TransactionManager { dependencies.transactionManager }
    private var recurringTransactionManager: RecurringTransactionManager { dependencies.recurringTransactionManager }

    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]

    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @State private var details: TransactionSnapshot?
    @State private var transactionToEdit: WalletTransaction?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    // MARK: - Related Records

    private var transactionWallet: Wallet? {
        guard let details else { return nil }
        return wallets.first { $0.id == details.walletID }
    }

    private var transactionCategory: TransactionCategory? {
        guard let details else { return nil }

        return TransactionCategoryResolver.matchingCategory(
            categoryID: details.categoryID,
            legacyName: details.category.rawValue,
            categories: categories
        )
    }

    // MARK: - Main View

    var body: some View {
        Group {
            if let details {
                TransactionDetailsForm(
                    transaction: details,
                    category: transactionCategory,
                    walletName: transactionWallet?.name ?? "Unknown",
                    currencyCode: transactionWallet?.currencyCode.rawValue ?? "GBP",
                    onEdit: openEditTransaction,
                    onDelete: { showDeleteConfirmation = true }
                )
            } else {
                ProgressView("Loading Transaction…")
            }
        }
        .navigationTitle("Transaction")
        .onAppear(perform: loadTransactionDetails)
        .sheet(
            item: $transactionToEdit,
            onDismiss: loadTransactionDetails
        ) { transaction in
            NavigationStack {
                AddEditTransactionView(
                    transaction: transaction
                )
            }
        }
        .confirmationDialog(
            "Delete Transaction?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                deleteTransaction()
            }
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

    // MARK: - Load Details

    private func loadTransactionDetails() {
        do {
            guard let transaction = try transactionManager.fetchTransaction(id: transactionID) else {
                dismiss()
                return
            }
            details = TransactionSnapshot(transaction)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    // MARK: - Edit Transaction

    private func openEditTransaction() {
        do {
            guard let transaction = try transactionManager.fetchTransaction(id: transactionID) else {
                throw TransactionManagerError.transactionNotFound
            }
            transactionToEdit = transaction
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    // MARK: - Delete Transaction

    private func deleteTransaction() {
        do {
            guard let transaction = try transactionManager.fetchTransaction(id: transactionID) else {
                throw TransactionManagerError.transactionNotFound
            }
            try transactionManager.deleteTransaction(transaction)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
