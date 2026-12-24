import Foundation

/// What the widget shows. The app writes it, the widget only reads it.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    let walletID: UUID
    let walletName: String
    let currencyCode: String
    let budgetAmount: Decimal
    let remainingBudget: Decimal

    /// Spending less income, never below zero.
    let usedAmount: Decimal

    /// Share of the budget used, within 0...1 for the progress bar.
    let usedFraction: Double

    /// The first moment after the wallet's current period.
    let periodEndExclusive: Date

    /// All expenses in the period, before income.
    let totalExpenses: Decimal

    /// Largest first. The smallest are combined when there are too many to list.
    let categories: [Category]

    /// Newest first.
    let recentTransactions: [Transaction]

    struct Category: Codable, Equatable, Sendable, Identifiable {
        let id: UUID
        let name: String
        let colorHex: String
        let amount: Decimal
    }

    struct Transaction: Codable, Equatable, Sendable, Identifiable {
        let id: UUID
        let title: String
        let categoryName: String
        let amount: Decimal
        let date: Date
    }
}

/// Storage shared by the app and the widget through their App Group.
nonisolated enum WidgetSnapshotStore {
    static let appGroupID = "group.com.priyammehta.notSimpleWallet"

    private static let key = "widgetSnapshot"

    static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: appGroupID)?.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: WidgetSnapshot?) {
        let defaults = UserDefaults(suiteName: appGroupID)

        guard let snapshot, let data = try? JSONEncoder().encode(snapshot) else {
            defaults?.removeObject(forKey: key)
            return
        }
        defaults?.set(data, forKey: key)
    }
}
