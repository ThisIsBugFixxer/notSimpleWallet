import Foundation
import SwiftData

/// Reads and writes the database for sync. It knows nothing about CloudKit,
/// so tests can run it in memory.
@MainActor
final class SyncStore {

    private let context: ModelContext
    private let journal: SyncJournal
    private let cacheManager: CacheManager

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

    /// The current version of a record, or nil if there is nothing to send.
    func item(for key: SyncKey) throws -> SyncItem? {
        if let state = try journal.state(for: key), let deletedAt = state.deletedAt {
            return SyncItem(
                key: key,
                updatedAt: deletedAt,
                isDeleted: true,
                mergedInto: state.mergedInto
            )
        }

        let encoder = JSONEncoder()

        switch key.kind {
        case .wallet:
            guard let wallet = try findWallet(key.id) else { return nil }
            let payload = WalletPayload(
                name: wallet.name,
                currencyCode: wallet.currencyCode,
                budgetAmount: "\(wallet.budgetAmount)",
                periodStartDay: wallet.periodStartDay,
                isDefault: wallet.isDefault,
                createdAt: wallet.createdAt
            )
            return SyncItem(
                key: key,
                updatedAt: wallet.updatedAt ?? wallet.createdAt,
                payload: try encoder.encode(payload)
            )

        case .category:
            guard let category = try findCategory(key.id) else { return nil }
            let payload = CategoryPayload(
                name: category.name,
                symbolName: category.symbolName,
                colorHex: category.colorHex,
                isPermanent: category.isPermanent,
                isFavourite: category.isFavourite,
                favouriteOrder: category.favouriteOrder
            )
            return SyncItem(
                key: key,
                updatedAt: category.updatedAt ?? Date(timeIntervalSince1970: 0),
                payload: try encoder.encode(payload)
            )

        case .rule:
            guard let rule = try findRule(key.id) else { return nil }
            let payload = RulePayload(
                amount: "\(rule.amount)",
                date: rule.date,
                category: rule.category,
                categoryID: rule.categoryID,
                note: rule.note,
                walletID: rule.walletID,
                frequency: rule.frequency,
                createdAt: rule.createdAt,
                lastGeneratedDate: rule.lastGeneratedDate
            )
            return SyncItem(
                key: key,
                updatedAt: rule.updatedAt ?? rule.createdAt,
                payload: try encoder.encode(payload)
            )

        case .transaction:
            guard let transaction = try findTransaction(key.id) else { return nil }
            let payload = TransactionPayload(
                amount: "\(transaction.amount)",
                date: transaction.date,
                category: transaction.category,
                categoryID: transaction.categoryID,
                note: transaction.note,
                walletID: transaction.walletID,
                origin: transaction.origin,
                recurringTransactionID: transaction.recurringTransactionID,
                createdAt: transaction.createdAt
            )
            return SyncItem(
                key: key,
                updatedAt: transaction.updatedAt ?? transaction.createdAt,
                payload: try encoder.encode(payload)
            )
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

        func replacement(for id: UUID?) throws -> UUID? {
            var current = id
            var seen: Set<UUID> = []

            while let candidate = current, !existing.contains(candidate) {
                guard seen.insert(candidate).inserted,
                      let state = try journal.state(for: SyncKey(.category, candidate)),
                      state.deletedAt != nil else { return nil }
                current = state.mergedInto ?? other
            }
            return current == id ? nil : current
        }

        for transaction in try context.fetch(FetchDescriptor<WalletTransaction>()) {
            if let newID = try replacement(for: transaction.categoryID) {
                transaction.categoryID = newID
                try journal.markPending(SyncKey(.transaction, transaction.id))
            }
        }
        for rule in try context.fetch(FetchDescriptor<RecurringTransaction>()) {
            if let newID = try replacement(for: rule.categoryID) {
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

    // MARK: - Models

    private func upsert(_ item: SyncItem) throws {
        guard let data = item.payload else { return }
        let decoder = JSONDecoder()
        let id = item.key.id

        switch item.key.kind {
        case .wallet:
            let payload = try decoder.decode(WalletPayload.self, from: data)
            let wallet = try findWallet(id) ?? {
                let new = Wallet(name: payload.name)
                new.id = id
                context.insert(new)
                return new
            }()
            wallet.name = payload.name
            wallet.currencyCode = payload.currencyCode
            wallet.budgetAmount = try decimal(payload.budgetAmount)
            wallet.periodStartDay = payload.periodStartDay
            wallet.isDefault = payload.isDefault
            wallet.createdAt = payload.createdAt
            wallet.updatedAt = item.updatedAt

        case .category:
            let payload = try decoder.decode(CategoryPayload.self, from: data)
            let category = try findCategory(id) ?? {
                let new = TransactionCategory(
                    id: id,
                    name: payload.name,
                    symbolName: payload.symbolName,
                    colorHex: payload.colorHex
                )
                context.insert(new)
                return new
            }()
            category.name = payload.name
            category.symbolName = payload.symbolName
            category.colorHex = payload.colorHex
            category.isPermanent = payload.isPermanent
            category.isFavourite = payload.isFavourite
            category.favouriteOrder = payload.favouriteOrder
            category.updatedAt = item.updatedAt

        case .rule:
            let payload = try decoder.decode(RulePayload.self, from: data)
            let amount = try decimal(payload.amount)
            let rule = try findRule(id) ?? {
                let new = RecurringTransaction(
                    amount: amount,
                    date: payload.date,
                    category: payload.category,
                    walletID: payload.walletID,
                    frequency: payload.frequency
                )
                new.id = id
                context.insert(new)
                return new
            }()
            rule.amount = amount
            rule.date = payload.date
            rule.category = payload.category
            rule.categoryID = payload.categoryID
            rule.note = payload.note
            rule.walletID = payload.walletID
            rule.frequency = payload.frequency
            rule.createdAt = payload.createdAt
            // Never move the generation marker backwards.
            rule.lastGeneratedDate = [rule.lastGeneratedDate, payload.lastGeneratedDate]
                .compactMap { $0 }
                .max()
            rule.updatedAt = item.updatedAt

        case .transaction:
            let payload = try decoder.decode(TransactionPayload.self, from: data)
            let amount = try decimal(payload.amount)
            let transaction = try findTransaction(id) ?? {
                let new = WalletTransaction(
                    amount: amount,
                    category: payload.category,
                    walletID: payload.walletID
                )
                new.id = id
                context.insert(new)
                return new
            }()
            transaction.amount = amount
            transaction.date = payload.date
            transaction.category = payload.category
            transaction.categoryID = payload.categoryID
            transaction.note = payload.note
            transaction.walletID = payload.walletID
            transaction.origin = payload.origin
            transaction.recurringTransactionID = payload.recurringTransactionID
            transaction.createdAt = payload.createdAt
            transaction.updatedAt = item.updatedAt
        }
    }

    private func decimal(_ text: String) throws -> Decimal {
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            throw CocoaError(.coderInvalidValue)
        }
        return value
    }

    private func deleteModel(_ key: SyncKey) throws {
        let model: (any PersistentModel)? = switch key.kind {
        case .wallet: try findWallet(key.id)
        case .category: try findCategory(key.id)
        case .rule: try findRule(key.id)
        case .transaction: try findTransaction(key.id)
        }
        if let model { context.delete(model) }
    }

    private func findWallet(_ id: UUID) throws -> Wallet? {
        try context.fetch(FetchDescriptor<Wallet>(predicate: #Predicate { $0.id == id })).first
    }

    private func findCategory(_ id: UUID) throws -> TransactionCategory? {
        try context.fetch(FetchDescriptor<TransactionCategory>(predicate: #Predicate { $0.id == id })).first
    }

    private func findRule(_ id: UUID) throws -> RecurringTransaction? {
        try context.fetch(FetchDescriptor<RecurringTransaction>(predicate: #Predicate { $0.id == id })).first
    }

    private func findTransaction(_ id: UUID) throws -> WalletTransaction? {
        try context.fetch(FetchDescriptor<WalletTransaction>(predicate: #Predicate { $0.id == id })).first
    }
}
