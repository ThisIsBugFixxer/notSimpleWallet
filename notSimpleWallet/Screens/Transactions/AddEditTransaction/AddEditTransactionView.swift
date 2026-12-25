import SwiftUI
import SwiftData

struct AddEditTransactionView: View {
    @Environment(AppDependencies.self) private var dependencies
    private var transactionManager: TransactionManager { dependencies.transactionManager }
    private var recurringTransactionManager: RecurringTransactionManager { dependencies.recurringTransactionManager }
    let transaction: TransactionSnapshot?
    let recurringTransaction: RecurringTransactionSnapshot?
    let initialWalletID: UUID?
    let onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]

    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    // MARK: - Form State

    @State private var direction: TransactionDirection
    @State private var amountText: String
    @State private var date: Date
    @State private var selectedCategoryID: UUID?
    @State private var note: String
    @State private var selectedWalletID: UUID?
    @State private var makeRecurring = false
    @State private var frequency: Frequency = .monthly
    @State private var recurrenceStartOption: RecurrenceStartOption = .currentPeriod
    @State private var showCategoryPicker = false

    // MARK: - Error Handling

    @State private var errorMessage = ""
    @State private var showError = false

    init(
        transaction: TransactionSnapshot? = nil,
        recurringTransaction: RecurringTransactionSnapshot? = nil,
        initialWalletID: UUID? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.transaction = transaction
        self.recurringTransaction = recurringTransaction
        self.initialWalletID = initialWalletID
        self.onClose = onClose

        let existingAmount = recurringTransaction?.amount ?? transaction?.amount ?? 0
        let positiveAmount = existingAmount < 0 ? -existingAmount : existingAmount
        let initialAmount = transaction == nil && recurringTransaction == nil
            ? ""
            : MoneyFormatter.editingText(for: positiveAmount)

        _direction = State(
            initialValue: existingAmount < 0
                || (transaction == nil && recurringTransaction == nil)
                ? .expense
                : .income
        )
        _amountText = State(initialValue: initialAmount)
        _date = State(
            initialValue: recurringTransaction?.date
                ?? transaction?.date
                ?? Date()
        )
        _selectedCategoryID = State(
            initialValue: recurringTransaction?.categoryID
                ?? transaction?.categoryID
        )
        _note = State(
            initialValue: recurringTransaction?.note
                ?? transaction?.note
                ?? ""
        )
        _selectedWalletID = State(
            initialValue: recurringTransaction?.walletID
                ?? transaction?.walletID
                ?? initialWalletID
        )
    }

    // MARK: - Derived State

    private var selectedWallet: Wallet? {
        wallets.first { $0.id == selectedWalletID }
    }

    private var legacyName: String {
        TransactionCategoryResolver.legacyName(
            recurringTransaction: recurringTransaction,
            transaction: transaction
        )
    }

    private var sortedCategories: [TransactionCategory] {
        TransactionCategoryResolver.sortedByName(categories)
    }

    private var favouriteCategories: [TransactionCategory] {
        TransactionCategoryResolver.favourites(categories)
    }

    private var selectedCategory: TransactionCategory? {
        TransactionCategoryResolver.selectedCategory(
            selectedID: selectedCategoryID,
            legacyName: legacyName,
            categories: categories
        )
    }

    // MARK: - Main View

    var body: some View {
        Form {
            Section {
                Picker("Transaction Type", selection: $direction) {
                    Text("Expense").tag(TransactionDirection.expense)
                    Text("Income").tag(TransactionDirection.income)
                }
                .pickerStyle(.segmented)
            }

            Section("Transaction Details") {
                HStack {
                    Text("Amount")
                    Spacer()
                    if let wallet = selectedWallet {
                        Text(wallet.currencyCode.symbol)
                            .foregroundStyle(.secondary)
                    }
                }

                TextField("0.00", text: $amountText)
                    .decimalKeyboard()

                // Four favourite category circles directly below the amount.
                FavouriteCategoryShortcuts(
                    favourites: favouriteCategories,
                    selectedCategoryID: selectedCategoryID,
                    onSelect: { selectedCategoryID = $0.id },
                    onAdd: { showCategoryPicker = true }
                )

                CategorySelectionRow(category: selectedCategory) {
                    showCategoryPicker = true
                }

                DatePicker("Date", selection: $date, displayedComponents: .date)

                Picker("Wallet", selection: $selectedWalletID) {
                    Text("Select Wallet").tag(UUID?.none)
                    ForEach(wallets) { wallet in
                        Text(wallet.name).tag(Optional(wallet.id))
                    }
                }

                TextField("Add a note (optional)", text: $note)
            }

            if transaction == nil && recurringTransaction == nil {
                RecurrenceSection(
                    makeRecurring: $makeRecurring,
                    frequency: $frequency,
                    startOption: $recurrenceStartOption
                )
            }

            if wallets.isEmpty {
                Section {
                    Text("Create a wallet before adding transactions.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(navigationTitle)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { closeView() }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SaveTransactionBar(isDisabled: wallets.isEmpty) {
                saveTransaction()
            }
        }
        .categoryPickerPresentation(
            isPresented: $showCategoryPicker,
            categories: sortedCategories,
            selectedCategoryID: $selectedCategoryID
        )
        .task {
            do {
                try dependencies.categoryManager.seedDefaultsAndMigrate()
                selectDefaultWalletIfNeeded()
                selectDefaultCategoryIfNeeded()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
        .alert("Unable to Save", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Navigation And Selection

    private var navigationTitle: String {
        if recurringTransaction != nil {
            return "Recurring Rule"
        } else if transaction != nil {
            return "Edit Transaction"
        } else {
            return "Add Transaction"
        }
    }

    private func closeView() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private func selectDefaultWalletIfNeeded() {
        if let selectedWalletID,
           wallets.contains(where: { $0.id == selectedWalletID }) {
            return
        }
        selectedWalletID = wallets.first(where: \.isDefault)?.id ?? wallets.first?.id
    }

    private func selectDefaultCategoryIfNeeded() {
        selectedCategoryID = TransactionCategoryResolver.defaultCategoryID(
            current: selectedCategoryID,
            legacyName: legacyName,
            categories: categories
        )
    }

    // MARK: - Save

    private func saveTransaction() {
        let input: ValidatedTransactionInput
        do {
            input = try TransactionFormValidator.validate(
                amountText: amountText,
                selectedWalletID: selectedWalletID,
                wallets: wallets,
                category: selectedCategory
            )
        } catch {
            errorMessage = error.localizedDescription
            showError = true
            return
        }

        let amount = input.amount
        let walletID = input.walletID
        let category = input.category

        let legacyValue = SpendingCategory.legacyValue(for: category.name)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            if recurringTransaction != nil {
                errorMessage = TransactionFormError.recurringRuleNotEditable.localizedDescription
                showError = true
                return
            }

            if let transaction {
                try transactionManager.updateTransaction(
                    id: transaction.id,
                    amount: amount,
                    direction: direction,
                    date: date,
                    category: legacyValue,
                    note: trimmedNote,
                    walletID: walletID,
                    categoryID: category.id
                )

            } else if makeRecurring {
                try recurringTransactionManager.createRecurringRule(
                    amount: amount,
                    direction: direction,
                    date: date,
                    category: legacyValue,
                    note: trimmedNote,
                    walletID: walletID,
                    frequency: frequency,
                    startOption: recurrenceStartOption,
                    categoryID: category.id
                )

            } else {
                try transactionManager.createTransaction(
                    amount: amount,
                    direction: direction,
                    date: date,
                    category: legacyValue,
                    note: trimmedNote,
                    walletID: walletID,
                    categoryID: category.id
                )
            }

            closeView()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
