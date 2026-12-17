import SwiftUI
import SwiftData

struct AddEditTransactionView: View {
    let transactionManager: TransactionManager
    let recurringTransactionManager: RecurringTransactionManager
    let transaction: WalletTransaction?
    let recurringTransaction: RecurringTransaction?
    let initialWalletID: UUID?
    let onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

#if os(iOS)
    @AppStorage("categoryPickerPosition") private var categoryPickerPosition = "right"
#endif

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
        transactionManager: TransactionManager,
        recurringTransactionManager: RecurringTransactionManager,
        transaction: WalletTransaction? = nil,
        recurringTransaction: RecurringTransaction? = nil,
        initialWalletID: UUID? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.transactionManager = transactionManager
        self.recurringTransactionManager = recurringTransactionManager
        self.transaction = transaction
        self.recurringTransaction = recurringTransaction
        self.initialWalletID = initialWalletID
        self.onClose = onClose

        let existingAmount = recurringTransaction?.amount ?? transaction?.amount ?? 0
        let positiveAmount = existingAmount < 0 ? -existingAmount : existingAmount
        let initialAmount = transaction == nil && recurringTransaction == nil
            ? ""
            : NSDecimalNumber(decimal: positiveAmount).stringValue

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

    private var sortedCategories: [TransactionCategory] {
        categories.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var favouriteCategories: [TransactionCategory] {
        categories
            .filter(\.isFavourite)
            .sorted { $0.favouriteOrder < $1.favouriteOrder }
            .prefix(4)
            .map { $0 }
    }

    private var selectedCategory: TransactionCategory? {
        if let selectedCategoryID,
           let category = categories.first(where: { $0.id == selectedCategoryID }) {
            return category
        }

        let legacyName = recurringTransaction?.category.rawValue
            ?? transaction?.category.rawValue
            ?? "Other"

        return categories.first {
            $0.name.caseInsensitiveCompare(legacyName) == .orderedSame
        } ?? categories.first(where: \.isPermanent)
            ?? categories.first
    }

    private var legacyCategory: SpendingCategory {
        SpendingCategory.legacyValue(for: selectedCategory?.name ?? "Other")
    }

#if os(iOS)
    private var categoryPickerAlignment: Alignment {
        switch categoryPickerPosition {
        case "left": .leading
        case "centre": .center
        default: .trailing
        }
    }
#endif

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
#if os(iOS)
                    .keyboardType(.decimalPad)
#endif

                // Four favourite category circles directly below the amount.
                favouriteCategoryShortcuts

                Button {
                    showCategoryPicker = true
                } label: {
                    HStack {
                        if let selectedCategory {
                            CategoryIconView(category: selectedCategory, size: 24)
                            Text(selectedCategory.name)
                        } else {
                            Image(systemName: "tag.fill")
                            Text("Choose Category")
                        }
                        Spacer()
                        Text("Choose Category")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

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
                Section("Recurring") {
                    Toggle("Make Recurring", isOn: $makeRecurring)

                    if makeRecurring {
                        Picker("Frequency", selection: $frequency) {
                            ForEach(Frequency.allCases) { item in
                                Text(item.rawValue.capitalized).tag(item)
                            }
                        }

                        Picker("Starts", selection: $recurrenceStartOption) {
                            ForEach(RecurrenceStartOption.allCases) { option in
                                Text(option.title(for: frequency)).tag(option)
                            }
                        }

                        Text(
                            recurrenceStartOption == .currentPeriod
                                ? "The first transaction is added now, using its scheduled date."
                                : "The first transaction is added when the selected period begins."
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }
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
            Button {
                saveTransaction()
            } label: {
                Text("Save Transaction")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.accentColor, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(wallets.isEmpty)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(.regularMaterial)
        }
        .sheet(isPresented: categoryPickerSheetBinding) {
            NavigationStack {
                CategoryPickerSheet(
                    categories: sortedCategories,
                    selectedCategoryID: $selectedCategoryID
                )
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
#if os(iOS)
        .overlay {
            if showCategoryPicker && horizontalSizeClass == .regular {
                GeometryReader { geometry in
                    ZStack {
                        Color.black.opacity(0.12)
                            .ignoresSafeArea()
                            .onTapGesture { showCategoryPicker = false }

                        NavigationStack {
                            CategoryPickerSheet(
                                categories: sortedCategories,
                                selectedCategoryID: $selectedCategoryID,
                                onSelect: { showCategoryPicker = false }
                            )
                        }
                        .frame(
                            width: min(360, max(280, geometry.size.width - 32)),
                            height: min(520, max(320, geometry.size.height - 32))
                        )
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .shadow(radius: 12)
                        .frame(
                            maxWidth: .infinity,
                            maxHeight: .infinity,
                            alignment: categoryPickerAlignment
                        )
                        .padding(12)
                    }
                }
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showCategoryPicker)
#endif
        .task {
            do {
                try CategoryManager(context: modelContext).seedDefaultsAndMigrate()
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

    private var categoryPickerSheetBinding: Binding<Bool> {
#if os(iOS)
        Binding(
            get: { showCategoryPicker && horizontalSizeClass != .regular },
            set: { showCategoryPicker = $0 }
        )
#else
        $showCategoryPicker
#endif
    }

    // MARK: - Favourite Shortcuts

    private var favouriteCategoryShortcuts: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                Spacer(minLength: 0)
                if index < favouriteCategories.count {
                    let category = favouriteCategories[index]
                    Button {
                        selectedCategoryID = category.id
                    } label: {
                        VStack(spacing: 6) {
                            CategoryIconView(
                                category: category,
                                size: 48,
                                isSelected: selectedCategoryID == category.id
                            )
                            Text(category.name)
                                .font(.caption2)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        showCategoryPicker = true
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 48, height: 48)
                                .background(Color.secondary.opacity(0.10), in: Circle())
                            Text("Add")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 6)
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
        if let selectedCategoryID,
           categories.contains(where: { $0.id == selectedCategoryID }) {
            return
        }

        let legacyName = recurringTransaction?.category.rawValue
            ?? transaction?.category.rawValue
            ?? "Other"
        selectedCategoryID = categories.first {
            $0.name.caseInsensitiveCompare(legacyName) == .orderedSame
        }?.id ?? categories.first(where: \.isPermanent)?.id
            ?? categories.first?.id
    }

    // MARK: - Save

    private func saveTransaction() {
        guard let amount = Decimal(
            string: amountText,
            locale: Locale(identifier: "en_GB")
        ), amount > 0 else {
            errorMessage = "Enter a valid positive amount."
            showError = true
            return
        }

        guard let walletID = selectedWalletID,
              wallets.contains(where: { $0.id == walletID }) else {
            errorMessage = "Please select a valid wallet."
            showError = true
            return
        }

        guard let category = selectedCategory else {
            errorMessage = "Please choose a category."
            showError = true
            return
        }

        let legacyValue = SpendingCategory.legacyValue(for: category.name)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            if recurringTransaction != nil {
                errorMessage = "Recurring rules cannot be edited. Delete the rule and create a new one."
                showError = true
                return
            }

            if let transaction {
                try transactionManager.updateTransaction(
                    transaction,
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
