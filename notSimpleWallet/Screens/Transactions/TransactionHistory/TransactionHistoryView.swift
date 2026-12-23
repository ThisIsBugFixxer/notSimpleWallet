import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

struct TransactionHistoryView: View {
    let wallet: Wallet

    @Environment(AppDependencies.self) private var dependencies
    @Environment(AppRouter.self) private var router
    @FocusState private var isSearchFocused: Bool
    @State private var shouldFocusSearchWhenFiltersAppear = false
    @State private var wideLayout = false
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

    private enum TransactionTypeFilter: String, CaseIterable, Identifiable {
        case all = "All", expenses = "Expenses", income = "Income"
        var id: String { rawValue }
    }

    private enum TransactionOriginFilter: String, CaseIterable, Identifiable {
        case any = "Any", manual = "Manual", recurring = "Recurring"
        var id: String { rawValue }
    }

    private enum TransactionSort: String, CaseIterable, Identifiable {
        case newest = "Newest", oldest = "Oldest", largest = "Largest"
        var id: String { rawValue }
    }

    private var allWalletSnapshots: [TransactionSnapshot] {
        allTransactions
            .lazy
            .filter { $0.walletID == wallet.id }
            .map(TransactionSnapshot.init)
            .sorted { $0.date > $1.date }
    }

    private var activePeriod: BudgetPeriod? {
        TransactionPeriodCalculator.period(
            mode: periodMode,
            anchorDate: anchorDate,
            customStart: customStart,
            customEnd: customEnd,
            walletStartDay: wallet.periodStartDay
        )
    }

    private var periodSnapshots: [TransactionSnapshot] {
        if periodMode == .all {
            return allWalletSnapshots
        }
        guard let period = activePeriod else { return [] }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: period.startDate)
        guard let endExclusive = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: period.endDate)
        ) else { return [] }

        return allWalletSnapshots.filter {
            $0.date >= start && $0.date < endExclusive
        }
    }

    /// Filters independent of category selection feed the chart so unselected
    /// categories remain available to add while the category filter is active.
    private var categoryBreakdownSnapshots: [TransactionSnapshot] {
        periodSnapshots.filter { item in
            if transactionType == .expenses && item.amount >= 0 { return false }
            if transactionType == .income && item.amount <= 0 { return false }
            if origin == .manual && item.origin != .manual { return false }
            if origin == .recurring && item.origin != .recurring { return false }

            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return item.note.localizedCaseInsensitiveContains(query) ||
                categoryName(for: item).localizedCaseInsensitiveContains(query)
        }
    }

    private var filteredSnapshots: [TransactionSnapshot] {
        let matching = categoryBreakdownSnapshots.filter { item in
            guard !selectedCategoryIDs.isEmpty else { return true }
            guard let categoryID = resolvedCategory(for: item)?.id else { return false }
            return selectedCategoryIDs.contains(categoryID)
        }

        switch sort {
        case .newest:
            return matching.sorted { $0.date > $1.date }
        case .oldest:
            return matching.sorted { $0.date < $1.date }
        case .largest:
            return matching.sorted { abs($0.amount) > abs($1.amount) }
        }
    }

    private var expenseTotal: Decimal {
        filteredSnapshots.reduce(0) {
            $0 + ($1.amount < 0 ? -$1.amount : 0)
        }
    }

    private var incomeTotal: Decimal {
        filteredSnapshots.reduce(0) {
            $0 + ($1.amount > 0 ? $1.amount : 0)
        }
    }

    /// Reuses the dashboard's category aggregation so chart behaviour stays consistent.
    private var categoryTotals: [CategoryTotal] {
        DashboardCalculator.categoryTotals(
            transactions: periodTransactionsForChart,
            categories: categories
        )
    }

    private var periodTransactionsForChart: [WalletTransaction] {
        let ids = Set(
            categoryBreakdownSnapshots
                .filter { $0.amount < 0 }
                .map(\.id)
        )
        return allTransactions.filter { ids.contains($0.id) }
    }

    private var isWideLayout: Bool {
        #if os(macOS)
        true
        #else
        wideLayout
        #endif
    }

    var body: some View {
        GeometryReader { geometry in
            #if os(macOS)
            let wide = true
            #else
            // Only use two panes when both can keep a comfortable reading width.
            // Narrower Duo/window sizes use the list and a full-width detail sheet.
            // Measure the available Transactions content column, not the full device width.
            let wide = geometry.size.width >= 680
            #endif

            Group {
                if wide {
                    splitLayout(width: geometry.size.width)
                } else {
                    compactLayout
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TransactionSurfaceColor.grouped)
            .onAppear { wideLayout = wide }
            .onChange(of: geometry.size) { _, size in
                #if os(macOS)
                wideLayout = true
                #else
                wideLayout = size.width >= 680
                #endif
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
                filterPanel(compact: true)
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
        .onChange(of: filteredSnapshots.map(\.id)) { _, visibleIDs in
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

    private var compactLayout: some View {
        VStack(spacing: 0) {
            periodHeader
            transactionList
        }
    }

    private func splitLayout(width: CGFloat) -> some View {
        // Give both panes explicit widths. The filters must not take priority
        // over the transaction list when SwiftUI negotiates the HStack size.
        let listWidth = min(max(width * 0.36, 270), 320)
        let dividerWidth: CGFloat = 1
        let detailWidth = max(0, width - listWidth - dividerWidth)

        return HStack(spacing: 0) {
            VStack(spacing: 0) {
                periodHeader
                transactionList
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
                    filterPanel(compact: false)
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

    private var periodHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(wallet.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(
                    periodMode == .all
                        ? "All transactions"
                        : activePeriod.map { TransactionPeriodCalculator.label(for: $0) }
                            ?? "Transactions"
                )
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }

            if periodMode != .custom && periodMode != .all {
                HStack {
                    Button { movePeriod(-1) } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(periodCountLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button { movePeriod(1) } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(isFuturePeriod)
                }
                .buttonStyle(.plain)
            } else {
                Text(periodCountLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(.background)
    }

    private var periodCountLabel: String {
        let count = filteredSnapshots.count
        return "\(count) transaction\(count == 1 ? "" : "s")"
    }

    private var isFuturePeriod: Bool {
        guard let selected = activePeriod,
              let current = TransactionPeriodCalculator.period(
                mode: periodMode,
                anchorDate: Date(),
                customStart: customStart,
                customEnd: customEnd,
                walletStartDay: wallet.periodStartDay
              ) else { return false }
        return selected.startDate >= current.startDate
    }

    private var transactionList: some View {
        List {
            if filteredSnapshots.isEmpty {
                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Try changing your filters or adding a transaction.")
                )
                .padding(.top, 40)
            } else {
                ForEach(groupedTransactions) { group in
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
        .background(TransactionSurfaceColor.secondary)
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
                    : TransactionSurfaceColor.secondary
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

    private var groupedTransactions: [TransactionDateGroup] {
        // Custom and single-day selections already have a complete date scope.
        if sort == .largest || periodMode == .daily || periodMode == .custom {
            return [
                TransactionDateGroup(
                    id: "unsectioned",
                    title: nil,
                    transactions: filteredSnapshots
                )
            ]
        }

        let calendar = Calendar.current
        let groups: [Date: [TransactionSnapshot]]

        if periodMode == .all {
            // Partition all history into wallet-specific financial months.
            groups = Dictionary(grouping: filteredSnapshots) { item in
                TransactionPeriodCalculator.financialMonth(
                    containing: item.date,
                    walletStartDay: wallet.periodStartDay,
                    calendar: calendar
                )?.startDate ?? calendar.startOfDay(for: item.date)
            }
        } else {
            let groupingComponent: Calendar.Component
            switch periodMode {
            case .all, .yearly:
                groupingComponent = .month
            case .weekly:
                groupingComponent = .day
            case .monthly:
                groupingComponent = .weekOfYear
            case .daily, .custom:
                groupingComponent = .day
            }

            groups = Dictionary(grouping: filteredSnapshots) { item in
                calendar.dateInterval(of: groupingComponent, for: item.date)?.start
                    ?? calendar.startOfDay(for: item.date)
            }
        }
        let keys = groups.keys.sorted { sort == .oldest ? $0 < $1 : $0 > $1 }

        return keys.map { key in
            TransactionDateGroup(
                id: String(key.timeIntervalSince1970),
                title: groupTitle(for: key, calendar: calendar),
                transactions: groups[key] ?? []
            )
        }
    }

    private func groupTitle(for date: Date, calendar: Calendar) -> String? {
        switch periodMode {
        case .all:
            guard let period = TransactionPeriodCalculator.financialMonth(
                containing: date,
                walletStartDay: wallet.periodStartDay,
                calendar: calendar
            ) else {
                return date.formatted(.dateTime.month(.wide).year())
            }
            return TransactionPeriodCalculator.label(for: period, calendar: calendar)
        case .weekly:
            return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        case .monthly:
            return monthlyWeekTitle(for: date, calendar: calendar)
        case .yearly:
            return date.formatted(.dateTime.month(.wide))
        case .daily, .custom:
            return nil
        }
    }

    private func monthlyWeekTitle(for weekStart: Date, calendar: Calendar) -> String {
        guard let period = activePeriod,
              let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else {
            return weekStart.formatted(.dateTime.day().month(.abbreviated).year())
        }

        let periodStart = calendar.startOfDay(for: period.startDate)
        let periodEnd = calendar.startOfDay(for: period.endDate)
        let weekEnd = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let start = max(calendar.startOfDay(for: interval.start), periodStart)
        let end = min(calendar.startOfDay(for: weekEnd), periodEnd)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.timeZone = calendar.timeZone

        let sameMonth = calendar.component(.year, from: start) == calendar.component(.year, from: end)
            && calendar.component(.month, from: start) == calendar.component(.month, from: end)
        let sameYear = calendar.component(.year, from: start) == calendar.component(.year, from: end)

        if sameMonth {
            formatter.dateFormat = "d"
            let first = formatter.string(from: start)
            formatter.dateFormat = "d MMM"
            return "\(first)–\(formatter.string(from: end))"
        }

        if sameYear {
            formatter.dateFormat = "d MMM"
            return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
        }

        formatter.dateFormat = "d MMM yyyy"
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }

    private func filterPanel(compact: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Filters")
                        .font(.title2.weight(.bold))
                    Spacer()
                    Button("Reset") { resetFilters() }
                        .font(.subheadline.weight(.semibold))
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("Search")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search transactions", text: $searchText)
                            .textFieldStyle(.plain)
                            .focused($isSearchFocused)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(11)
                    .background(.background, in: RoundedRectangle(cornerRadius: 11))
                }

                HStack(spacing: 10) {
                    summaryMetric(title: "Spent", amount: expenseTotal, tint: .primary)
                    summaryMetric(title: "Income", amount: incomeTotal, tint: .green)

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Matches")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(filteredSnapshots.count)")
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text("transactions")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(.background, in: RoundedRectangle(cornerRadius: 13))
                }

                filterSection("PERIOD") {
                    filterChips(TransactionPeriodMode.allCases, selection: $periodMode)
                    if periodMode == .custom {
                        DatePicker("Start date", selection: $customStart, displayedComponents: .date)
                        DatePicker("End date", selection: $customEnd, displayedComponents: .date)
                    }
                }

                SpendingBreakdownCard(
                    categoryTotals: categoryTotals,
                    totalExpenses: expenseTotal,
                    currencyCode: wallet.currencyCode.rawValue,
                    donutDiameter: compact ? 96 : 120,
                    selectedCategoryIDs: selectedCategoryIDs,
                    onCategoryTap: { category in
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if selectedCategoryIDs.contains(category.id) {
                                selectedCategoryIDs.remove(category.id)
                            } else {
                                selectedCategoryIDs.insert(category.id)
                            }
                        }
                    },
                    totalTitle: selectedCategoryIDs.isEmpty
                        ? "Total spending"
                        : "Selected category spending",
                    displayedTotal: expenseTotal
                )
                .frame(minHeight: 0)

                filterSection("TYPE") {
                    filterChips(TransactionTypeFilter.allCases, selection: $transactionType)
                }

                filterSection("ORIGIN") {
                    filterChips(TransactionOriginFilter.allCases, selection: $origin)
                }

                filterSection("SORT BY") {
                    filterChips(TransactionSort.allCases, selection: $sort)
                }
            }
            .padding(compact ? 16 : 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(TransactionSurfaceColor.grouped)
    }

    private func handlePendingSearchRequest() {
        guard router.showTransactionSearch else { return }

        router.showTransactionSearch = false
        shouldFocusSearchWhenFiltersAppear = true
        compactFilterPresented = true
    }

    private func summaryMetric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(MoneyFormatter.wholeAmount(amount, currencyCode: wallet.currencyCode.rawValue))
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(periodMode == .all ? "all time" : "selected period")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 13))
    }

    private func filterSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                    .font(.caption.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            content()
        }
    }

    private func filterChips<Option: Hashable & Identifiable & RawRepresentable>(
        _ options: [Option],
        selection: Binding<Option>
    ) -> some View where Option.RawValue == String {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(options) { option in
                    chip(option, selection: selection)
                }
            }
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 88), alignment: .leading)],
                alignment: .leading,
                spacing: 7
            ) {
                ForEach(options) { option in
                    chip(option, selection: selection)
                }
            }
        }
    }

    private func chip<Option: Hashable & Identifiable & RawRepresentable>(
        _ option: Option,
        selection: Binding<Option>
    ) -> some View where Option.RawValue == String {
        let active = selection.wrappedValue == option
        return Button {
            selection.wrappedValue = option
        } label: {
            Text(option.rawValue)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(active ? Color.white : Color.primary)
                .background(
                    active ? Color.accentColor : TransactionSurfaceColor.tertiary,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func resolvedCategory(for transaction: TransactionSnapshot) -> TransactionCategory? {
        TransactionCategoryResolver.matchingCategory(
            categoryID: transaction.categoryID,
            legacyName: transaction.category.rawValue,
            categories: categories
        )
    }

    private func categoryName(for transaction: TransactionSnapshot) -> String {
        resolvedCategory(for: transaction)?.name ?? transaction.category.rawValue
    }

    private func movePeriod(_ offset: Int) {
        guard let current = activePeriod else { return }
        let calendar = Calendar.current
        let target: Date?

        switch periodMode {
        case .all, .custom:
            target = nil
        case .daily:
            target = calendar.date(byAdding: .day, value: offset, to: current.startDate)
        case .weekly:
            target = calendar.date(byAdding: .weekOfYear, value: offset, to: current.startDate)
        case .monthly:
            let adjacent = offset < 0
                ? BudgetPeriodCalculator.previousPeriod(
                    before: current,
                    startDay: wallet.periodStartDay,
                    calendar: calendar
                )
                : BudgetPeriodCalculator.nextPeriod(
                    after: current,
                    startDay: wallet.periodStartDay,
                    calendar: calendar
                )
            target = adjacent?.startDate
        case .yearly:
            target = calendar.date(byAdding: .year, value: offset, to: current.startDate)
        }

        guard let target else { return }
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

    private enum TransactionSurfaceColor {
        static var grouped: Color {
            #if os(iOS)
            Color(uiColor: .systemGroupedBackground)
            #elseif os(macOS)
            Color(nsColor: .windowBackgroundColor)
            #else
            Color.gray.opacity(0.08)
            #endif
        }

        static var secondary: Color {
            #if os(iOS)
            Color(uiColor: .secondarySystemGroupedBackground)
            #elseif os(macOS)
            Color(nsColor: .controlBackgroundColor)
            #else
            Color.gray.opacity(0.04)
            #endif
        }

        static var tertiary: Color {
            #if os(iOS)
            Color(uiColor: .tertiarySystemGroupedBackground)
            #elseif os(macOS)
            Color(nsColor: .underPageBackgroundColor)
            #else
            Color.gray.opacity(0.12)
            #endif
        }
    }

    private struct TransactionDateGroup: Identifiable {
        let id: String
        let title: String?
        let transactions: [TransactionSnapshot]
    }

    private struct SelectedTransaction: Identifiable, Hashable {
        let id: UUID
    }
}
