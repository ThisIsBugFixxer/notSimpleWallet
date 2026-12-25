import Foundation
import SwiftData

/// Tidying that needs the whole picture, once a fetch has finished.
extension SyncStore {

    func hasWalletDeletions() throws -> Bool {
        try context.fetch(FetchDescriptor<SyncRecordState>())
            .contains { $0.deferredDeletionAt != nil }
    }

    /// Settles everything that needs the whole picture, then saves.
    /// Returns a message for the user when a wallet had to be restored.
    @discardableResult
    func finishFetch() throws -> String? {
        // First, so that a payment about to go can't restore a wallet.
        try removePaymentsOfDeletedRules()
        let restored = try settleWalletDeletions()
        try mergeDuplicateCategories()
        try relinkDeletedCategories()
        try limitFavourites()
        try keepOneDefaultWallet()

        for wallet in try context.fetch(FetchDescriptor<Wallet>()) {
            try cacheManager.invalidate(walletID: wallet.id)
        }
        try context.save()

        guard !restored.isEmpty else { return nil }
        return "\(restored.formatted(.list(type: .and))) was deleted on another device, "
            + "but it has transactions from this one, so it has been restored."
    }

    private func settleWalletDeletions() throws -> [String] {
        let states = try context.fetch(FetchDescriptor<SyncRecordState>())
        let transactions = try context.fetch(FetchDescriptor<WalletTransaction>())
        let rules = try context.fetch(FetchDescriptor<RecurringTransaction>())
        var restored: [String] = []

        for state in states {
            guard let deletedAt = state.deferredDeletionAt,
                  let key = SyncKey(recordName: state.recordName) else { continue }
            state.deferredDeletionAt = nil

            guard let wallet = try findWallet(key.id) else { continue }

            if transactions.contains(where: { $0.walletID == key.id })
                || rules.contains(where: { $0.walletID == key.id }) {
                try journal.saved(wallet)
                restored.append(wallet.name)
            } else {
                context.delete(wallet)
                state.deletedAt = deletedAt
            }
        }
        return restored
    }

    private func removePaymentsOfDeletedRules() throws {
        let transactions = try context.fetch(FetchDescriptor<WalletTransaction>())

        for transaction in transactions {
            guard let ruleID = transaction.recurringTransactionID,
                  let deletedAt = try journal.state(for: SyncKey(.rule, ruleID))?.deletedAt,
                  SyncMergeCalculator.removesOccurrence(
                    dated: transaction.date,
                    updatedAt: transaction.updatedAt,
                    ruleDeletedAt: deletedAt
                  ) else { continue }

            try journal.deleted(SyncKey(.transaction, transaction.id), at: deletedAt)
            context.delete(transaction)
        }
    }

    private func mergeDuplicateCategories() throws {
        let categories = try context.fetch(FetchDescriptor<TransactionCategory>())
        let groups = Dictionary(grouping: categories) { $0.name.lowercased() }

        for group in groups.values where group.count > 1 {
            guard let survivorID = SyncMergeCalculator.survivingCategory(
                among: group.map(\.id)
            ), let survivor = group.first(where: { $0.id == survivorID }) else { continue }

            // An untouched built-in category takes on the user's own version.
            if survivor.updatedAt == SyncMergeCalculator.untouched,
               let own = group.first(where: { $0.updatedAt != SyncMergeCalculator.untouched }) {
                survivor.symbolName = own.symbolName
                survivor.colorHex = own.colorHex
                survivor.isFavourite = own.isFavourite
                survivor.favouriteOrder = own.favouriteOrder
                survivor.updatedAt = own.updatedAt ?? Date(timeIntervalSince1970: 0)
                try journal.markPending(SyncKey(.category, survivorID))
            }

            for duplicate in group where duplicate.id != survivorID {
                try journal.deleted(SyncKey(.category, duplicate.id), mergedInto: survivorID)
                context.delete(duplicate)
            }
        }
    }

    /// Moves records off deleted categories, to the replacement or to Other.
    private func relinkDeletedCategories() throws {
        let categories = try context.fetch(FetchDescriptor<TransactionCategory>())
        let existing = Set(categories.map(\.id))
        let other = categories.first { $0.isPermanent }?.id

        // Each deleted category, and what replaced it if anything did.
        var deleted: [UUID: UUID?] = [:]
        for state in try context.fetch(FetchDescriptor<SyncRecordState>()) {
            guard state.deletedAt != nil,
                  let key = SyncKey(recordName: state.recordName),
                  key.kind == .category else { continue }
            deleted.updateValue(state.mergedInto, forKey: key.id)
        }

        func replacement(for id: UUID?) -> UUID? {
            id.flatMap {
                SyncMergeCalculator.replacementCategory(
                    for: $0, existing: existing, deleted: deleted, other: other
                )
            }
        }

        for transaction in try context.fetch(FetchDescriptor<WalletTransaction>()) {
            if let newID = replacement(for: transaction.categoryID) {
                transaction.categoryID = newID
                try journal.markPending(SyncKey(.transaction, transaction.id))
            }
        }
        for rule in try context.fetch(FetchDescriptor<RecurringTransaction>()) {
            if let newID = replacement(for: rule.categoryID) {
                rule.categoryID = newID
                try journal.markPending(SyncKey(.rule, rule.id))
            }
        }
    }

    private func limitFavourites() throws {
        let favourites = try context.fetch(FetchDescriptor<TransactionCategory>())
            .filter(\.isFavourite)
        let excess = SyncMergeCalculator.excessFavourites(
            favourites.map { ($0.id, $0.favouriteOrder) }
        )

        for category in favourites where excess.contains(category.id) {
            category.isFavourite = false
            try journal.markPending(SyncKey(.category, category.id))
        }
    }

    private func keepOneDefaultWallet() throws {
        let defaults = try context.fetch(FetchDescriptor<Wallet>()).filter(\.isDefault)
        guard defaults.count > 1,
              let survivor = SyncMergeCalculator.survivingDefault(
                among: defaults.map { ($0.id, $0.updatedAt ?? $0.createdAt) }
              ) else { return }

        for wallet in defaults where wallet.id != survivor {
            wallet.isDefault = false
            try journal.markPending(SyncKey(.wallet, wallet.id))
        }
    }
}
