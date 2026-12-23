import SwiftUI
import SwiftData

struct RecurringTransactionsView: View {
    let wallet: Wallet
    @Environment(AppDependencies.self) private var dependencies
    private var recurringTransactionManager: RecurringTransactionManager { dependencies.recurringTransactionManager }

    @Query(sort: \RecurringTransaction.date, order: .reverse)
    private var allRules: [RecurringTransaction]

    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @State private var ruleToDelete: RecurringTransaction?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    private var walletRules: [RecurringTransaction] {
        allRules.filter { $0.walletID == wallet.id }
    }

    var body: some View {
        List {
            if walletRules.isEmpty {
                ContentUnavailableView(
                    "No Recurring Transactions",
                    systemImage: "repeat",
                    description: Text("Recurring transactions you create will appear here.")
                )
            } else {
                ForEach(walletRules) { rule in
                    recurringRuleRow(rule)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                ruleToDelete = rule
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                ruleToDelete = rule
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete Rule", systemImage: "trash")
                            }
                        }
                }
            }
        }
        .navigationTitle("Recurring Transactions")
        .confirmationDialog(
            "Delete this recurring rule?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Rule", role: .destructive) {
                deleteSelectedRule()
            }
            Button("Cancel", role: .cancel) {
                ruleToDelete = nil
            }
        } message: {
            Text("Existing transactions created by this rule will remain in your wallet.")
        }
        .alert("Unable to Delete Rule", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .task {
            do {
                try dependencies.categoryManager.seedDefaultsAndMigrate()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func recurringRuleRow(_ rule: RecurringTransaction) -> some View {
        let category = resolvedCategory(for: rule)

        return HStack(spacing: 12) {
            if let category {
                CategoryIconView(category: category, size: 42)
            } else {
                Image(systemName: "repeat")
                    .font(.title3)
                    .foregroundStyle(.blue)
                    .frame(width: 42, height: 42)
                    .background(Color.blue.opacity(0.1), in: Circle())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(rule.note.isEmpty ? (category?.name ?? rule.category.rawValue) : rule.note)
                    .font(.headline)

                Text("\(category?.name ?? rule.category.rawValue) · \(rule.frequency.rawValue.capitalized) · \(rule.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("Recurring rule")
                    .font(.caption2)
                    .foregroundStyle(.blue)
            }

            Spacer()

            Text(rule.amount.formatted(.currency(code: wallet.currencyCode.rawValue)))
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private func resolvedCategory(for rule: RecurringTransaction) -> TransactionCategory? {
        if let id = rule.categoryID,
           let match = categories.first(where: { $0.id == id }) {
            return match
        }
        return categories.first {
            $0.name.caseInsensitiveCompare(rule.category.rawValue) == .orderedSame
        }
    }

    private func deleteSelectedRule() {
        guard let rule = ruleToDelete else { return }
        do {
            try recurringTransactionManager.deleteRecurringRule(rule)
            ruleToDelete = nil
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
