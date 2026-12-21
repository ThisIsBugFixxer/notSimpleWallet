import SwiftUI
import SwiftData

// MARK: - Transaction Snapshot

private struct TransactionDetailSnapshot {
    let id: UUID
    let amount: Decimal
    let date: Date
    let category: SpendingCategory
    let categoryID: UUID?
    let note: String
    let walletID: UUID
    let origin: TransactionOrigin

    init(_ transaction: WalletTransaction) {
        id = transaction.id
        amount = transaction.amount
        date = transaction.date
        category = transaction.category
        categoryID = transaction.categoryID
        note = transaction.note
        walletID = transaction.walletID
        origin = transaction.origin
    }
}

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

    @State private var details: TransactionDetailSnapshot?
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

        if let categoryID = details.categoryID,
           let match = categories.first(where: { $0.id == categoryID }) {
            return match
        }

        return categories.first {
            $0.name.caseInsensitiveCompare(details.category.rawValue) == .orderedSame
        }
    }

    // MARK: - Formatted Amount

    private var formattedAmount: String {
        guard let details else { return "" }

        let isExpense = details.amount < 0
        let amount = isExpense ? -details.amount : details.amount
        let currencyCode = transactionWallet?.currencyCode.rawValue ?? "GBP"
        let formatted = amount.formatted(.currency(code: currencyCode))
        return isExpense ? "-\(formatted)" : "+\(formatted)"
    }

    // MARK: - Main View

    var body: some View {
        Group {
            if let details {
                Form {
                    Section("Transaction Details") {
                        LabeledContent("Amount") {
                            Text(formattedAmount)
                                .fontWeight(.semibold)
                        }

                        LabeledContent("Category") {
                            HStack(spacing: 8) {
                                if let transactionCategory {
                                    CategoryIconView(category: transactionCategory, size: 24)
                                    Text(transactionCategory.name)
                                } else {
                                    Text(details.category.rawValue)
                                }
                            }
                        }

                        LabeledContent("Date") {
                            Text(details.date.formatted(date: .long, time: .omitted))
                        }

                        LabeledContent(
                            "Wallet",
                            value: transactionWallet?.name ?? "Unknown"
                        )

                        LabeledContent(
                            "Origin",
                            value: details.origin == .manual ? "Manual" : "Recurring"
                        )
                    }

                    if !details.note.isEmpty {
                        Section("Note") {
                            Text(details.note)
                        }
                    }

                    Section("Actions") {
                        Button {
                            openEditTransaction()
                        } label: {
                            Label("Edit Transaction", systemImage: "pencil")
                        }

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete Transaction", systemImage: "trash")
                        }
                    }
                }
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
            details = TransactionDetailSnapshot(transaction)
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
