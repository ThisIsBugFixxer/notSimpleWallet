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
                        TransactionRow(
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
        if let id = transaction.categoryID,
           let match = categories.first(where: { $0.id == id }) {
            return match
        }
        return categories.first {
            $0.name.caseInsensitiveCompare(transaction.category.rawValue) == .orderedSame
        }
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

private struct TransactionRow: View {
    let transaction: TransactionSnapshot
    let category: TransactionCategory?
    let currencyCode: String

    private var isExpense: Bool { transaction.amount < 0 }

    private var formattedAmount: String {
        let amount = isExpense ? -transaction.amount : transaction.amount
        let formatted = amount.formatted(.currency(code: currencyCode))
        return isExpense ? "-\(formatted)" : "+\(formatted)"
    }

    var body: some View {
        HStack(spacing: 12) {
            if let category {
                CategoryIconView(category: category, size: 40)
            } else {
                Image(systemName: isExpense ? "arrow.down.left" : "arrow.up.right")
                    .font(.title3)
                    .foregroundStyle(isExpense ? Color.secondary : Color.green)
                    .frame(width: 40, height: 40)
                    .background((isExpense ? Color.secondary : Color.green).opacity(0.1), in: Circle())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(
                    transaction.note.isEmpty
                        ? (category?.name ?? transaction.category.rawValue)
                        : transaction.note
                )
                .font(.headline)

                Text(
                    "\(category?.name ?? transaction.category.rawValue) · " +
                    transaction.date.formatted(date: .abbreviated, time: .omitted)
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if transaction.origin == .recurring {
                    Text("Recurring")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                }
            }

            Spacer()

            Text(formattedAmount)
                .fontWeight(.semibold)
                .foregroundStyle(isExpense ? Color.primary : Color.green)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
