import Foundation
import SwiftData

/// Converts between database models and sync items.
extension SyncStore {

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

    // MARK: - Models

    func upsert(_ item: SyncItem) throws {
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
        guard let value = Decimal(string: text) else {
            throw CocoaError(.coderInvalidValue)
        }
        return value
    }

    func deleteModel(_ key: SyncKey) throws {
        let model: (any PersistentModel)? = switch key.kind {
        case .wallet: try findWallet(key.id)
        case .category: try findCategory(key.id)
        case .rule: try findRule(key.id)
        case .transaction: try findTransaction(key.id)
        }
        if let model { context.delete(model) }
    }

    func findWallet(_ id: UUID) throws -> Wallet? {
        try context.fetch(FetchDescriptor<Wallet>(predicate: #Predicate { $0.id == id })).first
    }

    func findCategory(_ id: UUID) throws -> TransactionCategory? {
        try context.fetch(FetchDescriptor<TransactionCategory>(predicate: #Predicate { $0.id == id })).first
    }

    func findRule(_ id: UUID) throws -> RecurringTransaction? {
        try context.fetch(FetchDescriptor<RecurringTransaction>(predicate: #Predicate { $0.id == id })).first
    }

    func findTransaction(_ id: UUID) throws -> WalletTransaction? {
        try context.fetch(FetchDescriptor<WalletTransaction>(predicate: #Predicate { $0.id == id })).first
    }
}
