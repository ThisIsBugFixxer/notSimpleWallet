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

    @Query private var transactions: [WalletTransaction]

    @State private var periodMode: TransactionPeriodMode = .monthly
    @State private var anchorDate = Date()

    @State private var ruleIDToDelete: UUID?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    private var walletRules: [RecurringTransactionSnapshot] {
        allRules
            .filter { $0.walletID == wallet.id }
            .map(RecurringTransactionSnapshot.init)
    }

    private var periodHeader: some View {
        let figures = RecurringTotalCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            rules: allRules,
            categories: categories,
            mode: periodMode,
            anchorDate: anchorDate
        )
        let code = wallet.currencyCode.rawValue
        var total = "Total \(MoneyFormatter.fullAmount(figures.expenseTotal, currencyCode: code))"
        if figures.incomeTotal > 0 {
            total += " · Income \(MoneyFormatter.fullAmount(figures.incomeTotal, currencyCode: code))"
        }

        return RecurringPeriodHeader(
            mode: $periodMode,
            anchorDate: $anchorDate,
            period: figures.period,
            walletStartDay: wallet.periodStartDay,
            subtitle: total
        )
    }

    var body: some View {
        List {
            periodHeader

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
                                ruleIDToDelete = rule.id
                                showDeleteConfirmation = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                ruleIDToDelete = rule.id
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
                ruleIDToDelete = nil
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

    private func recurringRuleRow(_ rule: RecurringTransactionSnapshot) -> some View {
        let category = TransactionCategoryResolver.matchingCategory(
            categoryID: rule.categoryID,
            legacyName: rule.category.rawValue,
            categories: categories
        )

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

            Text(MoneyFormatter.fullAmount(rule.amount, currencyCode: wallet.currencyCode.rawValue))
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private func deleteSelectedRule() {
        guard let ruleID = ruleIDToDelete else { return }
        do {
            try recurringTransactionManager.deleteRecurringRule(id: ruleID)
            ruleIDToDelete = nil
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
