import Foundation

/// Builds the sheets of a wallet export.
enum WalletExportCalculator {

    static let transactionsSheetName = "Transactions"

    static func sheets(
        wallet: WalletSnapshot,
        transactions: [TransactionSnapshot],
        categories: [TransactionCategory],
        calendar: Calendar = .current
    ) -> [SpreadsheetSheet] {
        let own = transactions
            .filter { $0.walletID == wallet.id }
            .sorted { $0.date < $1.date }

        return [
            transactionsSheet(wallet: wallet, transactions: own, categories: categories),
            categorySheet(transactions: own, categories: categories),
            monthlySheet(wallet: wallet, transactions: own, calendar: calendar)
        ]
    }

    // MARK: - Raw Data

    /// The sheet that import reads back. See `WalletImportCalculator`.
    private static func transactionsSheet(
        wallet: WalletSnapshot,
        transactions: [TransactionSnapshot],
        categories: [TransactionCategory]
    ) -> SpreadsheetSheet {
        let header: [SpreadsheetCell] = WalletImportCalculator.Column.allCases
            .map { .header($0.rawValue) }

        let rows: [[SpreadsheetCell]] = transactions.map { transaction in
            [
                .text(transaction.id.uuidString),
                .date(transaction.date),
                .text(transaction.amount < 0 ? "Expense" : "Income"),
                .text(categoryName(transaction, categories)),
                .money(abs(transaction.amount)),
                .text(wallet.currencyCode.rawValue),
                .text(transaction.note),
                .dateTime(transaction.createdAt)
            ]
        }

        return SpreadsheetSheet(
            name: transactionsSheetName,
            columnWidths: [38, 12, 10, 18, 12, 10, 40, 18],
            rows: [header] + rows
        )
    }

    // MARK: - Summaries

    private static func categorySheet(
        transactions: [TransactionSnapshot],
        categories: [TransactionCategory]
    ) -> SpreadsheetSheet {
        let groups = Dictionary(grouping: transactions) { categoryName($0, categories) }
        let totals = groups.map { name, items in
            (name: name, expenses: expenses(items), income: income(items), count: items.count)
        }
        .sorted { ($1.expenses, $0.name) < ($0.expenses, $1.name) }

        var rows: [[SpreadsheetCell]] = [[
            .header("Category"), .header("Expenses"), .header("Income"), .header("Transactions")
        ]]
        rows += totals.map {
            [.text($0.name), .money($0.expenses), .money($0.income), .number($0.count)]
        }

        return SpreadsheetSheet(name: "By Category", columnWidths: [22, 14, 14, 14], rows: rows)
    }

    /// Totals for each of the wallet's financial months.
    private static func monthlySheet(
        wallet: WalletSnapshot,
        transactions: [TransactionSnapshot],
        calendar: Calendar
    ) -> SpreadsheetSheet {
        var months: [Date: (period: BudgetPeriod, items: [TransactionSnapshot])] = [:]

        for transaction in transactions {
            guard let period = BudgetPeriodCalculator.currentPeriod(
                containing: transaction.date,
                startDay: wallet.periodStartDay,
                calendar: calendar
            ) else { continue }
            months[period.startDate, default: (period, [])].items.append(transaction)
        }

        var rows: [[SpreadsheetCell]] = [[
            .header("From"), .header("To"), .header("Expenses"),
            .header("Income"), .header("Net Spending")
        ]]
        rows += months.keys.sorted().compactMap { start -> [SpreadsheetCell]? in
            guard let month = months[start] else { return nil }
            let spent = expenses(month.items)
            let earned = income(month.items)
            return [
                .date(month.period.startDate), .date(month.period.endDate),
                .money(spent), .money(earned), .money(spent - earned)
            ]
        }

        return SpreadsheetSheet(name: "Monthly Totals", columnWidths: [12, 12, 14, 14, 14], rows: rows)
    }

    // MARK: - Helpers

    private static func categoryName(
        _ transaction: TransactionSnapshot,
        _ categories: [TransactionCategory]
    ) -> String {
        TransactionCategoryResolver.matchingCategory(
            categoryID: transaction.categoryID,
            legacyName: transaction.category.rawValue,
            categories: categories
        )?.name ?? SpendingCategory.other.rawValue
    }

    private static func expenses(_ transactions: [TransactionSnapshot]) -> Decimal {
        transactions.reduce(Decimal.zero) { $1.amount < 0 ? $0 - $1.amount : $0 }
    }

    private static func income(_ transactions: [TransactionSnapshot]) -> Decimal {
        transactions.reduce(Decimal.zero) { $1.amount > 0 ? $0 + $1.amount : $0 }
    }
}
