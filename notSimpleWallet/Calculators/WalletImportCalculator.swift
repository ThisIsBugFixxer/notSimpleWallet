import CryptoKit
import Foundation

/// Checks a file before anything is imported, and works out what to add.
enum WalletImportCalculator {

    /// The columns of the raw data sheet, in export order.
    enum Column: String, CaseIterable {
        case id = "ID"
        case date = "Date"
        case type = "Type"
        case category = "Category"
        case amount = "Amount"
        case currency = "Currency"
        case note = "Note"
        case dateAdded = "Date Added"

        var isRequired: Bool {
            switch self {
            case .date, .type, .category, .amount: true
            case .id, .currency, .note, .dateAdded: false
            }
        }
    }

    static let rowLimit = 20_000
    static let problemLimit = 20

    struct Row: Equatable {
        var id: UUID?
        var date: Date
        var direction: TransactionDirection
        var amount: Decimal
        var categoryName: String
        var note: String
        var createdAt: Date?
    }

    struct Plan: Equatable {
        /// Rows to add, each with the ID it will have.
        var additions: [Row] = []
        /// Rows whose ID is already in this wallet.
        var alreadyPresent = 0
        /// New rows that match an existing transaction's details.
        var possibleDuplicates = 0
        var newCategoryNames: [String] = []
    }

    /// Every reason the file can't be imported. Nothing is imported unless
    /// the whole file is valid.
    struct Invalid: Error, Equatable {
        let problems: [String]
    }

    // MARK: - Reading Rows

    static func rows(
        from table: SpreadsheetTable,
        currencyCode: String,
        calendar: Calendar = .current
    ) throws -> [Row] {
        guard let headerRow = table.rows.first else {
            throw Invalid(problems: ["The file is empty."])
        }

        var positions: [Column: Int] = [:]
        var problems: [String] = []

        for (index, title) in headerRow.enumerated() {
            let title = trimmed(title)
            guard let column = Column.allCases.first(where: {
                $0.rawValue.caseInsensitiveCompare(title) == .orderedSame
            }) else { continue }

            if positions.updateValue(index, forKey: column) != nil {
                problems.append("The column \"\(column.rawValue)\" appears more than once.")
            }
        }

        let missing = Column.allCases.filter { $0.isRequired && positions[$0] == nil }
        if !missing.isEmpty {
            problems.append(
                "Missing required columns: \(missing.map(\.rawValue).joined(separator: ", "))."
            )
        }
        guard problems.isEmpty else { throw Invalid(problems: problems) }

        var rows: [Row] = []
        var seenIDs: Set<UUID> = []

        for (offset, cells) in table.rows.enumerated().dropFirst() {
            if cells.allSatisfy({ trimmed($0).isEmpty }) { continue }

            let line = offset + 1
            func value(_ column: Column) -> String {
                guard let index = positions[column], cells.indices.contains(index) else { return "" }
                return trimmed(cells[index])
            }
            var found: [String] = []
            func problem(_ message: String) { found.append("Row \(line): \(message)") }

            var id: UUID?
            let idText = value(.id)
            if !idText.isEmpty {
                id = UUID(uuidString: idText)
                if let id {
                    if !seenIDs.insert(id).inserted { problem("this ID is used twice.") }
                } else {
                    problem("ID isn't valid. Clear it to add a new transaction.")
                }
            }

            let date = Self.date(value(.date), uses1904: table.uses1904Dates, calendar: calendar)
            if date == nil { problem("Date must be yyyy-mm-dd.") }

            let direction: TransactionDirection? = switch value(.type).lowercased() {
            case "expense": .expense
            case "income": .income
            default: nil
            }
            if direction == nil { problem("Type must be Expense or Income.") }

            let amount = Self.amount(value(.amount))
            if amount == nil {
                problem("Amount must be above zero, like 12.50, with no symbol or minus sign.")
            }

            let category = value(.category)
            if category.isEmpty { problem("Category is empty.") }

            let currency = value(.currency)
            if !currency.isEmpty, currency.caseInsensitiveCompare(currencyCode) != .orderedSame {
                problem("Currency is \(currency), but this wallet uses \(currencyCode).")
            }

            if let date, let direction, let amount, found.isEmpty {
                rows.append(Row(
                    id: id,
                    date: date,
                    direction: direction,
                    amount: amount,
                    categoryName: category,
                    note: value(.note),
                    createdAt: dateAdded(value(.dateAdded), uses1904: table.uses1904Dates, calendar: calendar)
                ))
            }

            problems += found
            if problems.count >= problemLimit {
                problems = Array(problems.prefix(problemLimit))
                problems.append("Fix these, then try again to see any others.")
                break
            }
            if rows.count > rowLimit {
                throw Invalid(problems: ["The file has more than \(rowLimit) transactions."])
            }
        }

        guard problems.isEmpty else { throw Invalid(problems: problems) }
        guard !rows.isEmpty else { throw Invalid(problems: ["There are no transactions in the file."]) }
        return rows
    }

    // MARK: - Planning

    /// - Parameter existing: Transactions from every wallet.
    static func plan(
        rows: [Row],
        walletID: UUID,
        existing: [TransactionSnapshot],
        categoryNames: [String]
    ) -> Plan {
        let inWallet = existing.filter { $0.walletID == walletID }
        let walletIDs = Set(inWallet.map(\.id))
        let elsewhereIDs = Set(existing.map(\.id)).subtracting(walletIDs)
        let signatures = Set(inWallet.map {
            Signature(date: $0.date, amount: $0.amount, note: $0.note)
        })
        var knownCategories = Set(categoryNames.map { $0.lowercased() })
        var plan = Plan()

        for var row in rows {
            if let original = row.id {
                let copy = copyID(of: original, in: walletID)
                if walletIDs.contains(original) || walletIDs.contains(copy) {
                    plan.alreadyPresent += 1
                    continue
                }
                // It belongs to another wallet, so this one gets a copy.
                if elsewhereIDs.contains(original) { row.id = copy }
            }

            let signed = row.direction == .expense ? -row.amount : row.amount
            if signatures.contains(Signature(date: row.date, amount: signed, note: row.note)) {
                plan.possibleDuplicates += 1
            }

            if knownCategories.insert(row.categoryName.lowercased()).inserted {
                plan.newCategoryNames.append(row.categoryName)
            }

            row.id = row.id ?? UUID()
            plan.additions.append(row)
        }
        return plan
    }

    /// The same every time, so importing a file twice doesn't copy it twice.
    static func copyID(of original: UUID, in walletID: UUID) -> UUID {
        let b = Array(SHA256.hash(data: Data("\(walletID.uuidString)|\(original.uuidString)".utf8)))
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    private struct Signature: Hashable {
        let day: Date
        let amount: Decimal
        let note: String

        init(date: Date, amount: Decimal, note: String) {
            day = Calendar.current.startOfDay(for: date)
            self.amount = amount
            self.note = note.lowercased()
        }
    }

    // MARK: - Values

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A positive amount with at most two decimal places and a "." separator.
    static func amount(_ text: String) -> Decimal? {
        let pattern = #/[0-9]{1,12}(\.[0-9]+)?([eE]-?[0-9]+)?/#
        guard text.wholeMatch(of: pattern) != nil,
              let value = Decimal(string: text) else { return nil }

        var input = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, 2, .plain)

        // Excel stores 12.3 as 12.300000000000001. Real extra places are an error.
        guard abs(value - rounded) < Decimal(sign: .plus, exponent: -6, significand: 1),
              rounded > 0 else { return nil }
        return rounded
    }

    /// Reads "yyyy-mm-dd", or the day number an Excel date cell holds.
    static func date(_ text: String, uses1904: Bool, calendar: Calendar) -> Date? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone

        if let match = text.wholeMatch(of: #/([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})/#),
           let year = Int(match.1), let month = Int(match.2), let day = Int(match.3) {
            let parts = DateComponents(year: year, month: month, day: day, hour: 12)
            // `date(from:)` would turn 31 February into March.
            guard let date = gregorian.date(from: parts),
                  gregorian.component(.day, from: date) == day,
                  gregorian.component(.month, from: date) == month else { return nil }
            return date
        }

        // Day numbers from 1954 to 2119.
        guard let serial = Double(text), (20_000...80_000).contains(serial),
              let base = gregorian.date(from: DateComponents(year: 1899, month: 12, day: 30, hour: 12))
        else { return nil }
        return gregorian.date(byAdding: .day, value: Int(serial) + (uses1904 ? 1462 : 0), to: base)
    }

    /// Optional, so anything unreadable is simply ignored.
    private static func dateAdded(_ text: String, uses1904: Bool, calendar: Calendar) -> Date? {
        if let serial = Double(text), let noon = date(text, uses1904: uses1904, calendar: calendar) {
            let secondsFromNoon = (serial - serial.rounded(.down)) * 86_400 - 43_200
            return noon.addingTimeInterval(secondsFromNoon.rounded())
        }
        return date(String(text.prefix(10)), uses1904: uses1904, calendar: calendar)
    }
}
