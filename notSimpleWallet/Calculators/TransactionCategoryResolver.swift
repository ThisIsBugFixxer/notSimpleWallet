import Foundation

/// Pure category lookups used by the add / edit transaction form.
enum TransactionCategoryResolver {

    static let favouriteLimit = 4

    /// Name of the legacy category stored on an existing record, or "Other".
    static func legacyName(
        recurringTransaction: RecurringTransactionSnapshot?,
        transaction: TransactionSnapshot?
    ) -> String {
        recurringTransaction?.category.rawValue
            ?? transaction?.category.rawValue
            ?? "Other"
    }

    static func sortedByName(_ categories: [TransactionCategory]) -> [TransactionCategory] {
        categories.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    static func favourites(_ categories: [TransactionCategory]) -> [TransactionCategory] {
        categories
            .filter(\.isFavourite)
            .sorted { $0.favouriteOrder < $1.favouriteOrder }
            .prefix(favouriteLimit)
            .map { $0 }
    }

    /// The chosen category, falling back to the legacy name, then a permanent
    /// category, then the first one.
    static func selectedCategory(
        selectedID: UUID?,
        legacyName: String,
        categories: [TransactionCategory]
    ) -> TransactionCategory? {

        if let selectedID,
           let category = categories.first(where: { $0.id == selectedID }) {
            return category
        }

        return categories.first {
            $0.name.caseInsensitiveCompare(legacyName) == .orderedSame
        } ?? categories.first(where: \.isPermanent)
            ?? categories.first
    }

    /// The ID to select when the current selection is missing or no longer exists.
    static func defaultCategoryID(
        current: UUID?,
        legacyName: String,
        categories: [TransactionCategory]
    ) -> UUID? {

        if let current,
           categories.contains(where: { $0.id == current }) {
            return current
        }

        return categories.first {
            $0.name.caseInsensitiveCompare(legacyName) == .orderedSame
        }?.id ?? categories.first(where: \.isPermanent)?.id
            ?? categories.first?.id
    }

    /// The category a record belongs to: matched by ID, then by legacy name.
    static func matchingCategory(
        categoryID: UUID?,
        legacyName: String,
        categories: [TransactionCategory]
    ) -> TransactionCategory? {

        if let categoryID,
           let match = categories.first(where: { $0.id == categoryID }) {
            return match
        }

        return categories.first {
            $0.name.caseInsensitiveCompare(legacyName) == .orderedSame
        }
    }
}
