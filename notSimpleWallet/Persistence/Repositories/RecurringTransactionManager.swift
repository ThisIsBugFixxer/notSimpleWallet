import Foundation
import SwiftData

@MainActor
final class RecurringTransactionManager {

    private let context: ModelContext
    private let cacheManager: CacheManager?
    private let journal: SyncJournal?

    init(
        context: ModelContext,
        cacheManager: CacheManager? = nil,
        journal: SyncJournal? = nil
    ) {
        self.context = context
        self.cacheManager = cacheManager
        self.journal = journal
    }

    // MARK: - Create Rule And First Occurrence

    func createRecurringRule(
        amount: Decimal,
        direction: TransactionDirection,
        date: Date,
        category: SpendingCategory,
        note: String = "",
        walletID: UUID,
        frequency: Frequency,
        startOption: RecurrenceStartOption = .currentPeriod,
        categoryID: UUID? = nil
    ) throws -> RecurringTransaction {
        try validate(amount: amount, date: date, walletID: walletID)

        let walletDescriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate { $0.id == walletID }
        )

        guard let wallet = try context.fetch(walletDescriptor).first else {
            throw RecurringTransactionManagerError.walletNotFound
        }

        guard let firstOccurrenceDate = RecurringDateCalculator.firstOccurrenceDate(
            scheduleDate: date,
            frequency: frequency,
            startOption: startOption,
            wallet: wallet
        ) else {
            throw RecurringTransactionManagerError.invalidDate
        }

        let signedAmount = direction == .expense ? -amount : amount
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        // Keep the original scheduled date on the rule. This preserves dates
        // such as the 29th, 30th or 31st when a month has fewer days.
        let rule = RecurringTransaction(
            amount: signedAmount,
            date: date,
            category: category,
            note: trimmedNote,
            walletID: walletID,
            frequency: frequency,
            categoryID: categoryID
        )

        // Only create a wallet transaction immediately when the user chose
        // the current period. A next-period rule is saved now, but its first
        // occurrence is created by the generator when that period arrives.
        let firstTransaction: WalletTransaction?
        if startOption == .currentPeriod {
            firstTransaction = WalletTransaction(
                amount: signedAmount,
                date: firstOccurrenceDate,
                category: category,
                note: trimmedNote,
                walletID: walletID,
                origin: .recurring,
                recurringTransactionID: rule.id,
                categoryID: categoryID
            )
            firstTransaction?.id = SyncMergeCalculator.occurrenceID(
                ruleID: rule.id,
                date: firstOccurrenceDate,
                calendar: .current
            )
        } else {
            firstTransaction = nil
        }

        // For a next-period rule, record the current period as already checked.
        // This prevents the startup generator from creating the current period
        // occurrence before the selected next period begins.
        let generationCheckpoint = firstTransaction?.date ?? Date()

        try cacheManager?.invalidate(walletID: walletID)

        // Save the rule, optional first transaction and generation marker
        // together so they cannot be left partially written.
        try context.transaction {
            context.insert(rule)

            if let firstTransaction {
                context.insert(firstTransaction)
                try journal?.generated(firstTransaction)
            }

            rule.lastGeneratedDate = generationCheckpoint
            try journal?.saved(rule)
        }

        return rule
    }

    // MARK: - Fetch Rules

    func fetchRecurringRules() throws -> [RecurringTransaction] {
        let descriptor = FetchDescriptor<RecurringTransaction>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func fetchRecurringRules(for walletID: UUID) throws -> [RecurringTransaction] {
        let descriptor = FetchDescriptor<RecurringTransaction>(
            predicate: #Predicate { $0.walletID == walletID },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func fetchRecurringRule(id: UUID) throws -> RecurringTransaction? {
        let descriptor = FetchDescriptor<RecurringTransaction>(
            predicate: #Predicate { $0.id == id }
        )
        return try context.fetch(descriptor).first
    }

    // MARK: - Recurring Rules Are Not Editable

    /// Kept to provide a clear error to any older call site. Replace a rule
    /// by deleting it and creating a new one.
    func updateRecurringRule(
        _ rule: RecurringTransaction,
        amount: Decimal,
        direction: TransactionDirection,
        date: Date,
        category: SpendingCategory,
        note: String,
        walletID: UUID,
        frequency: Frequency,
        categoryID: UUID? = nil
    ) throws {
        throw RecurringTransactionManagerError.editingNotSupported
    }

    // MARK: - Delete Rule

    func deleteRecurringRule(_ rule: RecurringTransaction) throws {
        try deleteRecurringRule(id: rule.id)
    }

    func deleteRecurringRule(id: UUID) throws {
        guard let rule = try fetchRecurringRule(id: id) else {
            throw RecurringTransactionManagerError.ruleNotFound
        }

        let walletID = rule.walletID
        let deletedAt = Date()

        // Payments dated after the deletion go too, unless the user edited them.
        let payments = try context.fetch(FetchDescriptor<WalletTransaction>(
            predicate: #Predicate { $0.walletID == walletID }
        ))
        for payment in payments where payment.recurringTransactionID == id
            && SyncMergeCalculator.removesOccurrence(
                dated: payment.date,
                updatedAt: payment.updatedAt,
                ruleDeletedAt: deletedAt
            ) {
            try journal?.deleted(SyncKey(.transaction, payment.id), at: deletedAt)
            context.delete(payment)
        }

        try journal?.deleted(SyncKey(.rule, id), at: deletedAt)
        context.delete(rule)
        try cacheManager?.invalidate(walletID: walletID)
        try context.save()
    }

    // MARK: - Validation

    private func validate(
        amount: Decimal,
        date: Date,
        walletID: UUID
    ) throws {
        guard amount > 0 else {
            throw RecurringTransactionManagerError.invalidAmount
        }

        guard date.timeIntervalSince1970.isFinite else {
            throw RecurringTransactionManagerError.invalidDate
        }

        let descriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate { $0.id == walletID }
        )

        guard try context.fetchCount(descriptor) > 0 else {
            throw RecurringTransactionManagerError.walletNotFound
        }
    }
}

enum RecurringTransactionManagerError: LocalizedError {
    case invalidAmount
    case invalidDate
    case walletNotFound
    case ruleNotFound
    case editingNotSupported

    var errorDescription: String? {
        switch self {
        case .invalidAmount:
            return "Recurring amount must be greater than zero."
        case .invalidDate:
            return "Please enter a valid recurring date."
        case .walletNotFound:
            return "The selected wallet could not be found."
        case .ruleNotFound:
            return "The recurring rule could not be found."
        case .editingNotSupported:
            return "Recurring rules cannot be edited. Delete the rule and create a new one."
        }
    }
}
