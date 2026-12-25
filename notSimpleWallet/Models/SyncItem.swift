import Foundation

enum SyncKind: String, CaseIterable, Sendable {
    case wallet = "Wallet"
    case category = "Category"
    case rule = "RecurringRule"
    case transaction = "Transaction"
}

/// Identifies one synced record. The record name is "<kind>_<uuid>".
struct SyncKey: Hashable, Sendable {
    let kind: SyncKind
    let id: UUID

    var recordName: String { "\(kind.rawValue)_\(id.uuidString)" }

    init(_ kind: SyncKind, _ id: UUID) {
        self.kind = kind
        self.id = id
    }

    init?(recordName: String) {
        let parts = recordName.split(separator: "_", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let kind = SyncKind(rawValue: parts[0]),
              let id = UUID(uuidString: parts[1]) else { return nil }
        self.init(kind, id)
    }
}

/// One record as it travels to and from iCloud. A deletion is also a record,
/// so that it has a time to compare.
struct SyncItem: Sendable {
    let key: SyncKey
    let updatedAt: Date
    var isDeleted = false
    var mergedInto: UUID? = nil
    /// The encoded payload. Nil for deletions.
    var payload: Data? = nil
}

// MARK: - Payloads

struct WalletPayload: Codable {
    var name: String
    var currencyCode: Currency
    var budgetAmount: String
    var periodStartDay: Int
    var isDefault: Bool
    var createdAt: Date
}

struct CategoryPayload: Codable {
    var name: String
    var symbolName: String
    var colorHex: String
    var isPermanent: Bool
    var isFavourite: Bool
    var favouriteOrder: Int
}

struct RulePayload: Codable {
    var amount: String
    var date: Date
    var category: SpendingCategory
    var categoryID: UUID?
    var note: String
    var walletID: UUID
    var frequency: Frequency
    var createdAt: Date
    var lastGeneratedDate: Date?
}

struct TransactionPayload: Codable {
    var amount: String
    var date: Date
    var category: SpendingCategory
    var categoryID: UUID?
    var note: String
    var walletID: UUID
    var origin: TransactionOrigin
    var recurringTransactionID: UUID?
    var createdAt: Date
}
