import Foundation

enum TransactionTypeFilter: String, CaseIterable, Identifiable {
    case all = "All", expenses = "Expenses", income = "Income"
    var id: String { rawValue }
}

enum TransactionOriginFilter: String, CaseIterable, Identifiable {
    case any = "Any", manual = "Manual", recurring = "Recurring"
    var id: String { rawValue }
}

enum TransactionSort: String, CaseIterable, Identifiable {
    case newest = "Newest", oldest = "Oldest", largest = "Largest"
    var id: String { rawValue }
}

/// What the user has asked the Transactions screen to show.
struct TransactionHistoryQuery {
    var periodMode: TransactionPeriodMode = .monthly
    var anchorDate = Date()
    var customStart = Date()
    var customEnd = Date()
    var type: TransactionTypeFilter = .all
    var origin: TransactionOriginFilter = .any
    var searchText = ""
    var categoryIDs: Set<UUID> = []
    var sort: TransactionSort = .newest
}

/// One section of the history list. `title` is nil when the list has no headers.
struct TransactionDateGroup: Identifiable {
    let id: String
    let title: String?
    let transactions: [TransactionSnapshot]
}

/// Everything the Transactions screen shows for one wallet and query.
struct TransactionHistoryFigures {
    let period: BudgetPeriod?
    let transactions: [TransactionSnapshot]
    let groups: [TransactionDateGroup]
    let expenseTotal: Decimal
    let incomeTotal: Decimal
    let categoryTotals: [CategoryTotal]
}

/// Pure filtering, sorting, totalling and grouping behind the Transactions
/// screen. No SwiftUI and no database access.
enum TransactionHistoryCalculator {

    static func figures(
        wallet: Wallet,
        transactions: [WalletTransaction],
        categories: [TransactionCategory],
        query: TransactionHistoryQuery,
        calendar: Calendar = .current
    ) -> TransactionHistoryFigures {

        let period = TransactionPeriodCalculator.period(
            mode: query.periodMode,
            anchorDate: query.anchorDate,
            customStart: query.customStart,
            customEnd: query.customEnd,
            walletStartDay: wallet.periodStartDay,
            calendar: calendar
        )

        let range = period?.dateRange(calendar: calendar)
        let searchText = query.searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        // Every filter except categories. The chart uses this list, so that
        // unselected categories stay available to add to the selection.
        let breakdown = transactions
            .filter { transaction in
                guard transaction.walletID == wallet.id else { return false }
                if query.periodMode == .all { return true }
                return range?.contains(transaction.date) ?? false
            }
            .filter { matches($0, type: query.type, origin: query.origin) }
            .filter { matches($0, searchText: searchText, categories: categories) }

        let selected = breakdown.filter { transaction in
            guard !query.categoryIDs.isEmpty else { return true }
            guard let id = category(for: transaction, in: categories)?.id else { return false }
            return query.categoryIDs.contains(id)
        }

        let visible = sorted(selected.map(TransactionSnapshot.init), by: query.sort)

        return TransactionHistoryFigures(
            period: period,
            transactions: visible,
            groups: groups(
                visible,
                query: query,
                period: period,
                walletStartDay: wallet.periodStartDay,
                calendar: calendar
            ),
            expenseTotal: visible.reduce(Decimal.zero) { $1.amount < 0 ? $0 - $1.amount : $0 },
            incomeTotal: visible.reduce(Decimal.zero) { $1.amount > 0 ? $0 + $1.amount : $0 },
            categoryTotals: DashboardCalculator.categoryTotals(
                transactions: breakdown,
                categories: categories
            )
        )
    }

    // MARK: - Filtering

    private static func matches(
        _ transaction: WalletTransaction,
        type: TransactionTypeFilter,
        origin: TransactionOriginFilter
    ) -> Bool {
        if type == .expenses && transaction.amount >= 0 { return false }
        if type == .income && transaction.amount <= 0 { return false }
        if origin == .manual && transaction.origin != .manual { return false }
        if origin == .recurring && transaction.origin != .recurring { return false }
        return true
    }

    private static func matches(
        _ transaction: WalletTransaction,
        searchText: String,
        categories: [TransactionCategory]
    ) -> Bool {
        guard !searchText.isEmpty else { return true }
        let categoryName = category(for: transaction, in: categories)?.name
            ?? transaction.category.rawValue
        return transaction.note.localizedCaseInsensitiveContains(searchText)
            || categoryName.localizedCaseInsensitiveContains(searchText)
    }

    private static func category(
        for transaction: WalletTransaction,
        in categories: [TransactionCategory]
    ) -> TransactionCategory? {
        TransactionCategoryResolver.matchingCategory(
            categoryID: transaction.categoryID,
            legacyName: transaction.category.rawValue,
            categories: categories
        )
    }

    // MARK: - Sorting

    private static func sorted(
        _ transactions: [TransactionSnapshot],
        by sort: TransactionSort
    ) -> [TransactionSnapshot] {
        switch sort {
        case .newest:
            return transactions.sorted { $0.date > $1.date }
        case .oldest:
            return transactions.sorted { $0.date < $1.date }
        case .largest:
            return transactions.sorted { abs($0.amount) > abs($1.amount) }
        }
    }

    // MARK: - Grouping

    private static func groups(
        _ transactions: [TransactionSnapshot],
        query: TransactionHistoryQuery,
        period: BudgetPeriod?,
        walletStartDay: Int,
        calendar: Calendar
    ) -> [TransactionDateGroup] {

        let mode = query.periodMode

        // Custom and single-day selections already have a complete date scope.
        if query.sort == .largest || mode == .daily || mode == .custom {
            return [TransactionDateGroup(id: "unsectioned", title: nil, transactions: transactions)]
        }

        let grouped = Dictionary(grouping: transactions) { transaction -> Date in
            let start: Date?
            switch mode {
            case .all:
                // Partition all history into wallet-specific financial months.
                start = TransactionPeriodCalculator.financialMonth(
                    containing: transaction.date,
                    walletStartDay: walletStartDay,
                    calendar: calendar
                )?.startDate
            case .yearly:
                start = calendar.dateInterval(of: .month, for: transaction.date)?.start
            case .monthly:
                start = calendar.dateInterval(of: .weekOfYear, for: transaction.date)?.start
            case .weekly, .daily, .custom:
                start = calendar.dateInterval(of: .day, for: transaction.date)?.start
            }
            return start ?? calendar.startOfDay(for: transaction.date)
        }

        let keys = grouped.keys.sorted { query.sort == .oldest ? $0 < $1 : $0 > $1 }

        return keys.map { key in
            TransactionDateGroup(
                id: String(key.timeIntervalSince1970),
                title: title(
                    for: key,
                    mode: mode,
                    period: period,
                    walletStartDay: walletStartDay,
                    calendar: calendar
                ),
                transactions: grouped[key] ?? []
            )
        }
    }

    // MARK: - Group Titles

    private static func title(
        for date: Date,
        mode: TransactionPeriodMode,
        period: BudgetPeriod?,
        walletStartDay: Int,
        calendar: Calendar
    ) -> String? {
        switch mode {
        case .all:
            guard let month = TransactionPeriodCalculator.financialMonth(
                containing: date,
                walletStartDay: walletStartDay,
                calendar: calendar
            ) else {
                return date.formatted(.dateTime.month(.wide).year())
            }
            return TransactionPeriodCalculator.label(for: month, calendar: calendar)
        case .weekly:
            return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        case .monthly:
            return weekTitle(for: date, clippedTo: period, calendar: calendar)
        case .yearly:
            return date.formatted(.dateTime.month(.wide))
        case .daily, .custom:
            return nil
        }
    }

    /// A week's date range, cut off at the edges of the wallet's financial month.
    private static func weekTitle(
        for weekStart: Date,
        clippedTo period: BudgetPeriod?,
        calendar: Calendar
    ) -> String {
        guard let period,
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

        let sameYear = calendar.component(.year, from: start) == calendar.component(.year, from: end)
        let sameMonth = sameYear
            && calendar.component(.month, from: start) == calendar.component(.month, from: end)

        if sameMonth {
            formatter.dateFormat = "d"
            let first = formatter.string(from: start)
            formatter.dateFormat = "d MMM"
            return "\(first)–\(formatter.string(from: end))"
        }

        formatter.dateFormat = sameYear ? "d MMM" : "d MMM yyyy"
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
}
