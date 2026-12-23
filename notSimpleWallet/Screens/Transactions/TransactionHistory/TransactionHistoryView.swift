import SwiftUI
import SwiftData

struct TransactionHistoryView: View {
    let wallet: Wallet

    @Environment(AppDependencies.self) private var dependencies
    @Environment(AppRouter.self) private var router
    @FocusState private var isSearchFocused: Bool
    @State private var shouldFocusSearchWhenFiltersAppear = false
    @State private var contentWidth: CGFloat = 0
    @Query(sort: \WalletTransaction.date, order: .reverse) private var allTransactions: [WalletTransaction]
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    @State private var selectedTransactionID: UUID?
    @State private var periodMode: TransactionPeriodMode = .monthly
    @State private var anchorDate = Date()
    @State private var customStart = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var customEnd = Date()
    @State private var selectedCategoryIDs: Set<UUID> = []
    @State private var searchText = ""
    @State private var transactionType: TransactionTypeFilter = .all
    @State private var origin: TransactionOriginFilter = .any
    @State private var sort: TransactionSort = .newest
    @State private var compactFilterPresented = false
    @State private var showDeleteError = false
    @State private var errorMessage = ""

    private func makeFigures() -> TransactionHistoryFigures {
        TransactionHistoryCalculator.figures(
            wallet: wallet,
            transactions: allTransactions,
            categories: categories,
            query: TransactionHistoryQuery(
                periodMode: periodMode,
                anchorDate: anchorDate,
                customStart: customStart,
                customEnd: customEnd,
                type: transactionType,
                origin: origin,
                searchText: searchText,
                categoryIDs: selectedCategoryIDs,
                sort: sort
            )
        )
    }

    private var isWideLayout: Bool {
        PlatformLayout.usesTwoPanes(width: contentWidth)
    }

    var body: some View {
        // Calculated once per update and shared by the list, header and filters.
        let figures = makeFigures()

        return GeometryReader { geometry in
            // Measure the Transactions content column, not the full device width.
            let wide = PlatformLayout.usesTwoPanes(width: geometry.size.width)

            Group {
                if wide {
                    splitLayout(width: geometry.size.width, figures: figures)
                } else {
                    compactLayout(figures)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.surfaceGrouped)
            .onAppear { contentWidth = geometry.size.width }
            .onChange(of: geometry.size) { _, size in
                contentWidth = size.width
            }
        }
        .navigationTitle("Transactions")
        .toolbar {
            if !isWideLayout {
                ToolbarItem(placement: .primaryAction) {
                    Button { compactFilterPresented = true } label: {
                        Label("Filters", systemImage: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Open transaction filters")
                }
            }
        }
        .sheet(isPresented: $compactFilterPresented) {
            NavigationStack {
                filterPanel(compact: true, figures: makeFigures())
                    .navigationTitle("Filters")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { compactFilterPresented = false }
                        }
                    }
            }
        }
        .sheet(item: compactSelection) { selected in
            NavigationStack {
                TransactionDetailView(transactionID: selected.id)
            }
        }
        .alert("Unable to Delete Transaction", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .onChange(of: wallet.id) { _, _ in
            resetSelectionAndFilters()
        }
        .onChange(of: figures.transactions.map(\.id)) { _, visibleIDs in
            if let selectedTransactionID, !visibleIDs.contains(selectedTransactionID) {
                self.selectedTransactionID = nil
            }
        }
        .onAppear {
            handlePendingSearchRequest()
        }
        .onChange(of: router.showTransactionSearch) { _, requested in
            if requested {
                handlePendingSearchRequest()
            }
        }
        .onChange(of: compactFilterPresented) { _, presented in
            guard presented, shouldFocusSearchWhenFiltersAppear else { return }
            Task { @MainActor in
                await Task.yield()
                isSearchFocused = true
                shouldFocusSearchWhenFiltersAppear = false
            }
        }
    }

    private var compactSelection: Binding<SelectedTransaction?> {
        Binding(
            get: {
                isWideLayout ? nil : selectedTransactionID.map(SelectedTransaction.init(id:))
            },
            set: {
                if $0 == nil { selectedTransactionID = nil }
            }
        )
    }

    private func compactLayout(_ figures: TransactionHistoryFigures) -> some View {
        VStack(spacing: 0) {
            periodHeader(figures)
            transactionList(figures)
        }
    }

    private func splitLayout(width: CGFloat, figures: TransactionHistoryFigures) -> some View {
        // Give both panes explicit widths. The filters must not take priority
        // over the transaction list when SwiftUI negotiates the HStack size.
        let listWidth = min(max(width * 0.36, 270), 320)
        let dividerWidth: CGFloat = 1
        let detailWidth = max(0, width - listWidth - dividerWidth)

        return HStack(spacing: 0) {
            VStack(spacing: 0) {
                periodHeader(figures)
                transactionList(figures)
            }
            .frame(width: listWidth)
            .frame(minHeight: 0, maxHeight: .infinity)

            Divider()
                .frame(width: dividerWidth)

            Group {
                if let selectedTransactionID {
                    TransactionDetailPanel(transactionID: selectedTransactionID) {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            self.selectedTransactionID = nil
                        }
                    }
                    .padding(12)
                    .id(selectedTransactionID)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    filterPanel(compact: false, figures: figures)
                        .transition(.opacity)
                }
            }
            .frame(width: detailWidth)
            .frame(minHeight: 0, maxHeight: .infinity)
        }
        .frame(width: width)
        .frame(minHeight: 0, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.2), value: selectedTransactionID)
    }

    private func periodHeader(_ figures: TransactionHistoryFigures) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(wallet.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(
                    periodMode == .all
                        ? "All transactions"
                        : figures.period.map { TransactionPeriodCalculator.label(for: $0) }
                            ?? "Transactions"
                )
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }

            if periodMode != .custom && periodMode != .all {
                HStack {
                    Button { movePeriod(-1, from: figures.period) } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(countLabel(figures.transactions.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button { movePeriod(1, from: figures.period) } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(isLatestPeriod(figures.period))
                }
                .buttonStyle(.plain)
            } else {
                Text(countLabel(figures.transactions.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(.background)
    }

    private func countLabel(_ count: Int) -> String {
        "\(count) transaction\(count == 1 ? "" : "s")"
    }

    private func isLatestPeriod(_ period: BudgetPeriod?) -> Bool {
        guard let period else { return false }
        return TransactionPeriodCalculator.isCurrentOrFuture(
            period,
            mode: periodMode,
            walletStartDay: wallet.periodStartDay
        )
    }

    private func transactionList(_ figures: TransactionHistoryFigures) -> some View {
        List {
            if figures.transactions.isEmpty {
                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Try changing your filters or adding a transaction.")
                )
                .padding(.top, 40)
            } else {
                ForEach(figures.groups) { group in
                    if let title = group.title {
                        Section {
                            transactionRows(group.transactions)
                        } header: {
                            Text(title)
                        }
                    } else {
                        transactionRows(group.transactions)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.surfaceSecondary)
    }

    @ViewBuilder
    private func transactionRows(_ transactions: [TransactionSnapshot]) -> some View {
        ForEach(transactions) { transaction in
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    selectedTransactionID = transaction.id
                }
            } label: {
                TransactionHistoryRow(
                    transaction: transaction,
                    category: resolvedCategory(for: transaction),
                    currencyCode: wallet.currencyCode.rawValue
                )
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowSeparator(.visible)
            .listRowInsets(EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12))
            .listRowBackground(
                selectedTransactionID == transaction.id
                    ? Color.accentColor.opacity(0.08)
                    : Color.surfaceSecondary
            )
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
                    Label("Delete Transaction", systemImage: "trash")
                }
            }
        }
    }

    private func filterPanel(compact: Bool, figures: TransactionHistoryFigures) -> some View {
        TransactionFilterPanel(
            compact: compact,
            figures: figures,
            currencyCode: wallet.currencyCode.rawValue,
            searchText: $searchText,
            isSearchFocused: $isSearchFocused,
            periodMode: $periodMode,
            customStart: $customStart,
            customEnd: $customEnd,
            selectedCategoryIDs: $selectedCategoryIDs,
            transactionType: $transactionType,
            origin: $origin,
            sort: $sort,
            onReset: resetFilters
        )
    }

    private func handlePendingSearchRequest() {
        guard router.showTransactionSearch else { return }

        router.showTransactionSearch = false
        shouldFocusSearchWhenFiltersAppear = true
        compactFilterPresented = true
    }

    private func resolvedCategory(for transaction: TransactionSnapshot) -> TransactionCategory? {
        TransactionCategoryResolver.matchingCategory(
            categoryID: transaction.categoryID,
            legacyName: transaction.category.rawValue,
            categories: categories
        )
    }

    private func movePeriod(_ offset: Int, from period: BudgetPeriod?) {
        guard let period,
              let target = TransactionPeriodCalculator.anchorDate(
                steppingFrom: period,
                by: offset,
                mode: periodMode,
                walletStartDay: wallet.periodStartDay
              ) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            anchorDate = target
        }
    }

    private func resetFilters() {
        searchText = ""
        selectedCategoryIDs.removeAll()
        transactionType = .all
        periodMode = .monthly
        anchorDate = Date()
        customStart = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        customEnd = Date()
        origin = .any
        sort = .newest
    }

    private func resetSelectionAndFilters() {
        selectedTransactionID = nil
        resetFilters()
    }

    private func deleteTransaction(_ snapshot: TransactionSnapshot) {
        do {
            guard let transaction = try dependencies.transactionManager.fetchTransaction(id: snapshot.id) else {
                throw TransactionManagerError.transactionNotFound
            }
            try dependencies.transactionManager.deleteTransaction(transaction)
            if selectedTransactionID == snapshot.id {
                selectedTransactionID = nil
            }
        } catch {
            errorMessage = error.localizedDescription
            showDeleteError = true
        }
    }

    private struct SelectedTransaction: Identifiable, Hashable {
        let id: UUID
    }
}
