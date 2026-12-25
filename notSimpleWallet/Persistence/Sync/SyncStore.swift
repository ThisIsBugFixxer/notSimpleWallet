import Foundation
import SwiftData

/// Reads and writes the database for sync. It knows nothing about CloudKit,
/// so tests can run it in memory.
@MainActor
final class SyncStore {

    let context: ModelContext
    let journal: SyncJournal
    let cacheManager: CacheManager

    init(context: ModelContext, journal: SyncJournal, cacheManager: CacheManager) {
        self.context = context
        self.journal = journal
        self.cacheManager = cacheManager
    }

    // MARK: - Outgoing

    func pendingKeys() throws -> [SyncKey] {
        let descriptor = FetchDescriptor<SyncRecordState>(
            predicate: #Predicate { $0.isPending }
        )
        return try context.fetch(descriptor).compactMap {
            SyncKey(recordName: $0.recordName)
        }
    }

    func systemFields(for key: SyncKey) throws -> Data? {
        try journal.state(for: key)?.systemFields
    }

    func setSystemFields(_ data: Data?, for key: SyncKey) throws {
        try journal.ensureState(for: key).systemFields = data
    }

    /// Called when the server has accepted a version. Returns false if the
    /// record changed again while it was uploading.
    func confirmUpload(of key: SyncKey, updatedAt: Date) throws -> Bool {
        guard let state = try journal.state(for: key) else { return true }
        if let current = try item(for: key), current.updatedAt > updatedAt {
            return false
        }
        state.isPending = false
        return true
    }

    func save() throws {
        try context.save()
    }

    // MARK: - Incoming

    /// Applies one record from iCloud. Call `finishFetch` after the last one.
    func apply(_ item: SyncItem) throws {
        let local = try self.item(for: item.key)

        if SyncMergeCalculator.decide(
            localUpdatedAt: local?.updatedAt,
            remoteUpdatedAt: item.updatedAt
        ) == .keepLocal {
            try journal.ensureState(for: item.key).isPending = true
            return
        }

        let state = try journal.ensureState(for: item.key)
        state.isPending = false
        state.deferredDeletionAt = nil

        guard !item.isDeleted else {
            // A wallet waits, because the deletions of its contents may
            // still be on their way.
            if item.key.kind == .wallet, try findWallet(item.key.id) != nil {
                state.deferredDeletionAt = item.updatedAt
                return
            }
            try deleteModel(item.key)
            state.deletedAt = item.updatedAt
            state.mergedInto = item.mergedInto
            return
        }

        state.deletedAt = nil
        state.mergedInto = nil
        try upsert(item)
    }

    // MARK: - Account Changes

    /// Starts tracking records that existed before sync did.
    func trackUntrackedRecords() throws {
        for key in try allKeys() where try journal.state(for: key) == nil {
            try journal.markPending(key)
        }
        try context.save()
    }

    /// Queues everything for a fresh upload.
    func markEverythingPending() throws {
        try trackUntrackedRecords()
        for state in try context.fetch(FetchDescriptor<SyncRecordState>()) {
            state.systemFields = nil
            state.isPending = true
        }
        try context.save()
    }

    /// The iCloud copy was deleted. Keep this device's data and don't put it
    /// back unless the user changes something.
    func forgetCloudCopy() throws {
        for state in try context.fetch(FetchDescriptor<SyncRecordState>()) {
            state.systemFields = nil
            state.isPending = false
        }
        try context.save()
    }

    /// Removes all synced data, for when the user signs out of iCloud.
    func removeAllData() throws {
        for wallet in try context.fetch(FetchDescriptor<Wallet>()) {
            try cacheManager.invalidate(walletID: wallet.id)
        }
        // One at a time, so that `@Query` views update.
        try deleteAll(WalletTransaction.self)
        try deleteAll(RecurringTransaction.self)
        try deleteAll(BudgetSummary.self)
        try deleteAll(Wallet.self)
        try deleteAll(TransactionCategory.self)
        try deleteAll(SyncRecordState.self)
        try context.save()
    }

    private func deleteAll<Model: PersistentModel>(_ type: Model.Type) throws {
        for model in try context.fetch(FetchDescriptor<Model>()) {
            context.delete(model)
        }
    }

    private func allKeys() throws -> [SyncKey] {
        try context.fetch(FetchDescriptor<Wallet>()).map { SyncKey(.wallet, $0.id) }
            + context.fetch(FetchDescriptor<TransactionCategory>()).map { SyncKey(.category, $0.id) }
            + context.fetch(FetchDescriptor<RecurringTransaction>()).map { SyncKey(.rule, $0.id) }
            + context.fetch(FetchDescriptor<WalletTransaction>()).map { SyncKey(.transaction, $0.id) }
    }
}
