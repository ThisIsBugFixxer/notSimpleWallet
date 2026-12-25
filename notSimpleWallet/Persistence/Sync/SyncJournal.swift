import Foundation
import SwiftData

/// Notes what changed, so it can be uploaded. Managers call this before they
/// save, which stores the note together with the change itself.
@MainActor
final class SyncJournal {

    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: - User Changes

    func saved(_ wallet: Wallet) throws {
        wallet.updatedAt = Date()
        try markPending(SyncKey(.wallet, wallet.id))
    }

    func saved(_ category: TransactionCategory) throws {
        category.updatedAt = Date()
        try markPending(SyncKey(.category, category.id))
    }

    func saved(_ rule: RecurringTransaction) throws {
        rule.updatedAt = Date()
        try markPending(SyncKey(.rule, rule.id))
    }

    func saved(_ transaction: WalletTransaction) throws {
        transaction.updatedAt = Date()
        try markPending(SyncKey(.transaction, transaction.id))
    }

    func deleted(
        _ key: SyncKey,
        at date: Date = Date(),
        mergedInto: UUID? = nil
    ) throws {
        let state = try ensureState(for: key)
        state.deletedAt = date
        state.deferredDeletionAt = nil
        state.mergedInto = mergedInto
        state.isPending = true
    }

    // MARK: - Automatic Changes

    /// Uploads a record without moving its timestamp, so automatic changes
    /// never beat something the user did.
    func markPending(_ key: SyncKey) throws {
        let state = try ensureState(for: key)
        state.deletedAt = nil
        state.isPending = true
    }

    /// A payment created from a recurring rule.
    func generated(_ transaction: WalletTransaction) throws {
        transaction.updatedAt = SyncMergeCalculator.untouched
        try markPending(SyncKey(.transaction, transaction.id))
    }

    /// A built-in category. Any change from another device beats it.
    func seeded(_ category: TransactionCategory) throws {
        category.updatedAt = SyncMergeCalculator.untouched
        try markPending(SyncKey(.category, category.id))
    }

    // MARK: - State

    func isDeleted(_ key: SyncKey) throws -> Bool {
        try state(for: key)?.deletedAt != nil
    }

    func state(for key: SyncKey) throws -> SyncRecordState? {
        let name = key.recordName
        let descriptor = FetchDescriptor<SyncRecordState>(
            predicate: #Predicate { $0.recordName == name }
        )
        return try context.fetch(descriptor).first
    }

    func ensureState(for key: SyncKey) throws -> SyncRecordState {
        if let existing = try state(for: key) { return existing }
        let state = SyncRecordState(recordName: key.recordName)
        context.insert(state)
        return state
    }
}
