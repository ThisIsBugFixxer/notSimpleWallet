import Foundation
import SwiftData

@MainActor
final class RecurringTransactionGenerator {

    private let context: ModelContext
    private let journal: SyncJournal?

    init(context: ModelContext, journal: SyncJournal? = nil) {
        self.context = context
        self.journal = journal
    }

    // MARK: - Generate Current Period Occurrences

    /// Creates at most one occurrence per recurring rule for the current period.
    /// Missed earlier periods are deliberately not backfilled.
    func generateMissingTransactions(
        for wallet: Wallet,
        through date: Date = Date(),
        calendar: Calendar = .current
    ) throws -> [WalletTransaction] {
        let walletID = wallet.id

        let walletDescriptor = FetchDescriptor<Wallet>(
            predicate: #Predicate {
                $0.id == walletID
            }
        )

        guard try context.fetchCount(walletDescriptor) > 0 else {
            throw TransactionManagerError.walletNotFound
        }

        let ruleDescriptor = FetchDescriptor<RecurringTransaction>(
            predicate: #Predicate {
                $0.walletID == walletID
            }
        )
        let rules = try context.fetch(ruleDescriptor)

        var generatedTransactions: [WalletTransaction] = []
        var duplicateMessages: [String] = []

        for rule in rules {
            guard let occurrenceDate = RecurringDateCalculator.occurrenceDate(
                for: rule,
                wallet: wallet,
                asOf: date,
                calendar: calendar
            ) else {
                continue
            }

            // A legacy rule with no generation date must not start before its
            // original scheduled date.
            if rule.lastGeneratedDate == nil,
               calendar.startOfDay(for: occurrenceDate)
                    < calendar.startOfDay(for: rule.date) {
                continue
            }

            if let lastGeneratedDate = rule.lastGeneratedDate {
                // This period has already been processed. Do not recreate a
                // transaction even if the user manually deleted it.
                if RecurringDateCalculator.isSamePeriod(
                    lastGeneratedDate,
                    occurrenceDate,
                    frequency: rule.frequency,
                    wallet: wallet,
                    calendar: calendar
                ) {
                    continue
                }

                // The rule may have been created with "Next..." selected.
                // Do not create an earlier period while its first occurrence
                // is already scheduled for a later period.
                if RecurringDateCalculator.isPeriodAfter(
                    lastGeneratedDate,
                    occurrenceDate,
                    frequency: rule.frequency,
                    wallet: wallet,
                    calendar: calendar
                ) {
                    continue
                }
            }

            let occurrenceStart = calendar.startOfDay(for: occurrenceDate)
            guard let occurrenceEnd = calendar.date(
                byAdding: .day,
                value: 1,
                to: occurrenceStart
            ) else {
                continue
            }

            let ruleID = rule.id
            let occurrenceID = SyncMergeCalculator.occurrenceID(
                ruleID: ruleID,
                date: occurrenceDate,
                calendar: calendar
            )

            // Already made (perhaps on another device), or deleted by the user.
            let sameIDDescriptor = FetchDescriptor<WalletTransaction>(
                predicate: #Predicate { $0.id == occurrenceID }
            )
            if try context.fetchCount(sameIDDescriptor) > 0
                || journal?.isDeleted(SyncKey(.transaction, occurrenceID)) == true {
                rule.lastGeneratedDate = occurrenceDate
                try context.save()
                continue
            }

            let transactionDescriptor = FetchDescriptor<WalletTransaction>(
                predicate: #Predicate {
                    $0.walletID == walletID &&
                    $0.recurringTransactionID == ruleID &&
                    $0.date >= occurrenceStart &&
                    $0.date < occurrenceEnd
                }
            )

            let existingTransaction = try context.fetch(
                transactionDescriptor
            ).first

            if let existingTransaction {
                // Recovery path: the transaction exists, but lastGeneratedDate
                // was not advanced. Repair both pieces of state in one save.
                try context.transaction {
                    rule.lastGeneratedDate = occurrenceDate
                }

                duplicateMessages.append(
                    diagnosticDetails(
                        for: existingTransaction,
                        rule: rule,
                        wallet: wallet
                    )
                )
                continue
            }

            let newTransaction = WalletTransaction(
                amount: rule.amount,
                date: occurrenceDate,
                category: rule.category,
                note: rule.note,
                walletID: rule.walletID,
                origin: .recurring,
                recurringTransactionID: rule.id,
                categoryID: rule.categoryID
            )

            newTransaction.id = occurrenceID

            // The transaction and its generation marker are committed together.
            try context.transaction {
                context.insert(newTransaction)
                try journal?.generated(newTransaction)
                rule.lastGeneratedDate = occurrenceDate
            }

            generatedTransactions.append(newTransaction)
        }

        // Collect diagnostics so the root view can show one popup after
        // it has refreshed all wallets.
        duplicateMessages.forEach(RecurringGenerationDiagnostics.record)

        return generatedTransactions
    }

    // MARK: - Diagnostic Details

    private func diagnosticDetails(
        for transaction: WalletTransaction,
        rule: RecurringTransaction,
        wallet: Wallet
    ) -> String {
        let categoryName: String
        if let categoryID = transaction.categoryID {
            let descriptor = FetchDescriptor<TransactionCategory>(
                predicate: #Predicate { $0.id == categoryID }
            )
            categoryName = (try? context.fetch(descriptor).first?.name)
                ?? transaction.category.rawValue
        } else {
            categoryName = transaction.category.rawValue
        }

        let description = transaction.note.isEmpty
            ? categoryName
            : transaction.note

        let amount = transaction.amount.formatted(
            .currency(code: wallet.currencyCode.rawValue)
        )

        return """
        Existing transaction found; duplicate creation skipped.

        Description: \(description)
        Amount: \(amount)
        Date: \(transaction.date.formatted(date: .long, time: .omitted))
        Category: \(categoryName)
        Wallet: \(wallet.name)
        Recurring Rule ID: \(rule.id.uuidString)
        Transaction ID: \(transaction.id.uuidString)

        Action: lastGeneratedDate repaired.
        """
    }
}
