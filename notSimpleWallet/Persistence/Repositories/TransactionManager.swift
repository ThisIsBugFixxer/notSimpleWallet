import Foundation
import SwiftData

@MainActor
final class TransactionManager {

    private let context: ModelContext
    private let cacheManager: CacheManager?

    init(
        context: ModelContext,
        cacheManager: CacheManager? = nil
    ) {
        self.context = context
        self.cacheManager = cacheManager
    }

    // MARK: - Create

    func createTransaction(
        amount: Decimal,
        direction: TransactionDirection = .expense,
        date: Date = Date(),
        category: SpendingCategory,
        note: String = "",
        walletID: UUID,
        categoryID: UUID? = nil
    ) throws -> WalletTransaction {
        try validate(
            amount: amount,
            date: date,
            walletID: walletID,
            categoryID: categoryID
        )

        let signedAmount = direction == .expense ? -amount : amount
        let transaction = WalletTransaction(
            amount: signedAmount,
            date: date,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            walletID: walletID,
            origin: .manual,
            categoryID: categoryID
        )

        context.insert(transaction)
        try cacheManager?.invalidate(walletID: walletID)
        try context.save()
        cacheManager?.refreshAfterChange(walletID: walletID)
        return transaction
    }

    // MARK: - Read: Single Transaction

    func fetchTransaction(id: UUID) throws -> WalletTransaction? {
        let descriptor = FetchDescriptor<WalletTransaction>(
            predicate: #Predicate { $0.id == id }
        )
        return try context.fetch(descriptor).first
    }

    // MARK: - Read: Wallet Transactions

    func fetchTransactions(for walletID: UUID) throws -> [WalletTransaction] {
        guard try walletExists(walletID) else {
            throw TransactionManagerError.walletNotFound
        }

        let descriptor = FetchDescriptor<WalletTransaction>(
            predicate: #Predicate { $0.walletID == walletID },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    // MARK: - Read: Financial Period

    func fetchTransactions(
        for walletID: UUID,
        from startDate: Date,
        through endDate: Date,
        calendar: Calendar = .current
    ) throws -> [WalletTransaction] {
        guard startDate <= endDate else {
            throw TransactionManagerError.invalidDateRange
        }
        guard try walletExists(walletID) else {
            throw TransactionManagerError.walletNotFound
        }

        let startInclusive = calendar.startOfDay(for: startDate)
        guard let endExclusive = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: endDate)
        ) else {
            throw TransactionManagerError.invalidDate
        }

        let descriptor = FetchDescriptor<WalletTransaction>(
            predicate: #Predicate {
                $0.walletID == walletID &&
                $0.date >= startInclusive &&
                $0.date < endExclusive
            },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    // MARK: - Search

    func searchTransactions(
        for walletID: UUID,
        searchText: String
    ) throws -> [WalletTransaction] {
        let transactions = try fetchTransactions(for: walletID)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return transactions }

        let categories = try context.fetch(FetchDescriptor<TransactionCategory>())
        let categoryNamesByID = Dictionary(
            categories.map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )

        return transactions.filter { transaction in
            let categoryName = transaction.categoryID.flatMap {
                categoryNamesByID[$0]
            } ?? transaction.category.rawValue

            return transaction.note.localizedCaseInsensitiveContains(query) ||
                categoryName.localizedCaseInsensitiveContains(query)
        }
    }

    // MARK: - Update

    func updateTransaction(
        _ transaction: WalletTransaction,
        amount: Decimal,
        direction: TransactionDirection,
        date: Date,
        category: SpendingCategory,
        note: String,
        walletID: UUID,
        categoryID: UUID? = nil
    ) throws {
        try validate(
            amount: amount,
            date: date,
            walletID: walletID,
            categoryID: categoryID
        )

        guard let storedTransaction = try fetchTransaction(id: transaction.id) else {
            throw TransactionManagerError.transactionNotFound
        }

        let previousWalletID = storedTransaction.walletID
        let signedAmount = direction == .expense ? -amount : amount

        storedTransaction.amount = signedAmount
        storedTransaction.date = date
        storedTransaction.category = category
        // Preserve a custom category for older call sites that do not yet pass
        // categoryID. The category form always passes the newly selected ID.
        storedTransaction.categoryID = categoryID ?? storedTransaction.categoryID
        storedTransaction.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        storedTransaction.walletID = walletID

        try cacheManager?.invalidate(walletID: previousWalletID)
        if previousWalletID != walletID {
            try cacheManager?.invalidate(walletID: walletID)
        }

        // Keep the original origin and recurring-rule reference.
        try context.save()

        cacheManager?.refreshAfterChange(walletID: previousWalletID)
        if previousWalletID != walletID {
            cacheManager?.refreshAfterChange(walletID: walletID)
        }
    }

    // MARK: - Delete

    func deleteTransaction(_ transaction: WalletTransaction) throws {
        guard let storedTransaction = try fetchTransaction(id: transaction.id) else {
            throw TransactionManagerError.transactionNotFound
        }

        let walletID = storedTransaction.walletID
        context.delete(storedTransaction)
        try cacheManager?.invalidate(walletID: walletID)
        try context.save()
        cacheManager?.refreshAfterChange(walletID: walletID)
    }

    // MARK: - Validation

    private func validate(
        amount: Decimal,
        date: Date,
        walletID: UUID,
        categoryID: UUID? = nil
    ) throws {
        guard amount > 0 else {
            throw TransactionManagerError.invalidAmount
        }
        guard date.timeIntervalSince1970.isFinite else {
            throw TransactionManagerError.invalidDate
        }
        guard try walletExists(walletID) else {
            throw TransactionManagerError.walletNotFound
        }

        if let categoryID {
            let descriptor = FetchDescriptor<TransactionCategory>(
                predicate: #Predicate { $0.id == categoryID }
            )
            guard try context.fetchCount(descriptor) > 0 else {
                throw TransactionManagerError.categoryNotFound
            }
        }
    }

    // MARK: - Wallet Validation

    private func walletExists(_ walletID: UUID) throws -> Bool {
        let descriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate { $0.id == walletID }
        )
        return try context.fetchCount(descriptor) > 0
    }
}

// MARK: - Transaction Errors

enum TransactionManagerError: LocalizedError {
    case invalidAmount
    case invalidDate
    case invalidDateRange
    case walletNotFound
    case transactionNotFound
    case categoryNotFound

    var errorDescription: String? {
        switch self {
        case .invalidAmount:
            return "Transaction amount must be greater than zero."
        case .invalidDate:
            return "Please enter a valid transaction date."
        case .invalidDateRange:
            return "The start date must be before the end date."
        case .walletNotFound:
            return "The selected wallet could not be found."
        case .transactionNotFound:
            return "The transaction could not be found."
        case .categoryNotFound:
            return "The selected category could not be found. Please choose another category."
        }
    }
}
