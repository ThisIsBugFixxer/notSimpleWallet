import SwiftUI
import SwiftData

struct TransactionHistoryView: View {
    let wallet: Wallet
    @Environment(AppDependencies.self) private var dependencies
    private var transactionManager: TransactionManager { dependencies.transactionManager }
    private var recurringTransactionManager: RecurringTransactionManager { dependencies.recurringTransactionManager }

    @Query(sort: \WalletTransaction.date, order: .reverse)
    private var allTransactions: [WalletTransaction]

    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @State private var selectedTransactionID: SelectedTransactionID?
    @State private var showError = false
    @State private var errorMessage = ""

    // Rows hold plain snapshots, never the model objects, so a row that is
    // still on screen while its transaction is being deleted cannot crash.
    private var walletTransactions: [TransactionSnapshot] {
        allTransactions
            .filter { $0.walletID == wallet.id }
            .map(TransactionSnapshot.init)
    }

    var body: some View {
        List {
            if walletTransactions.isEmpty {
                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Your transactions will appear here.")
                )
            } else {
                ForEach(walletTransactions) { transaction in
                    Button {
                        selectedTransactionID = SelectedTransactionID(id: transaction.id)
                    } label: {
                        TransactionHistoryRow(
                            transaction: transaction,
                            category: resolvedCategory(for: transaction),
                            currencyCode: wallet.currencyCode.rawValue
                        )
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            deleteTransaction(transaction)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        Button(role: .destructive) {
                            deleteTransaction(transaction)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Transactions")
        .sheet(item: $selectedTransactionID) { selected in
            NavigationStack {
                TransactionDetailView(
                    transactionID: selected.id
                )
            }
        }
        .alert("Unable to Delete Transaction", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private func resolvedCategory(for transaction: TransactionSnapshot) -> TransactionCategory? {
        TransactionCategoryResolver.matchingCategory(
            categoryID: transaction.categoryID,
            legacyName: transaction.category.rawValue,
            categories: categories
        )
    }

    private func deleteTransaction(_ snapshot: TransactionSnapshot) {
        do {
            guard let transaction = try transactionManager.fetchTransaction(id: snapshot.id) else {
                throw TransactionManagerError.transactionNotFound
            }
            try transactionManager.deleteTransaction(transaction)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

private struct SelectedTransactionID: Identifiable {
    let id: UUID
}
