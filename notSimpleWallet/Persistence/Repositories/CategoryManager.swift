import Foundation
import SwiftData

@MainActor
final class CategoryManager {
    private let context: ModelContext
    private let journal: SyncJournal?

    init(context: ModelContext, journal: SyncJournal? = nil) {
        self.context = context
        self.journal = journal
    }

    /// Built-in categories have the same ID on every device.
    private static func defaultID(_ number: Int) -> UUID {
        UUID(uuidString: "00000000-0000-4000-8000-00000000000\(number)")!
    }

    // MARK: - Defaults And Legacy Migration

    /// Seeds the original categories once, then links existing transactions
    /// and recurring rules to matching category records.
    func seedDefaultsAndMigrate() throws {
        var categories = try context.fetch(FetchDescriptor<TransactionCategory>())

        if categories.isEmpty {
            let defaults: [(String, String, String)] = [
                ("Food", "fork.knife", "F97316"),
                ("Transport", "car.fill", "0EA5E9"),
                ("Shopping", "bag.fill", "8B5CF6"),
                ("Bills", "doc.text.fill", "16A34A"),
                ("Entertainment", "film.fill", "DB2777"),
                ("Other", "ellipsis.circle.fill", "64748B")
            ]

            for (index, item) in defaults.enumerated() {
                let category = TransactionCategory(
                    id: Self.defaultID(index + 1),
                    name: item.0,
                    symbolName: item.1,
                    colorHex: item.2,
                    isPermanent: item.0 == "Other",
                    isFavourite: index < 4,
                    favouriteOrder: index
                )
                context.insert(category)
                try journal?.seeded(category)
            }
            try context.save()
            categories = try context.fetch(FetchDescriptor<TransactionCategory>())
        }

        // Other is the permanent fallback category. Restore it if an older
        // development database has no category records yet or was incomplete.
        var other = categories.first {
            $0.name.caseInsensitiveCompare("Other") == .orderedSame
        }

        if other == nil {
            let newOther = TransactionCategory(
                id: Self.defaultID(6),
                name: "Other",
                symbolName: "ellipsis.circle.fill",
                colorHex: "64748B",
                isPermanent: true
            )
            context.insert(newOther)
            try journal?.seeded(newOther)
            other = newOther
        }

        guard let other else { return }
        other.isPermanent = true

        // Include a newly restored Other category in the migration lookup.
        if !categories.contains(where: { $0.id == other.id }) {
            categories.append(other)
        }

        let categoriesByName = Dictionary(
            categories.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let transactions = try context.fetch(FetchDescriptor<WalletTransaction>())
        for transaction in transactions where transaction.categoryID == nil {
            let legacyName = transaction.category.rawValue.lowercased()
            transaction.categoryID = categoriesByName[legacyName]?.id ?? other.id
            try journal?.markPending(SyncKey(.transaction, transaction.id))
        }

        let rules = try context.fetch(FetchDescriptor<RecurringTransaction>())
        for rule in rules where rule.categoryID == nil {
            let legacyName = rule.category.rawValue.lowercased()
            rule.categoryID = categoriesByName[legacyName]?.id ?? other.id
            try journal?.markPending(SyncKey(.rule, rule.id))
        }

        try context.save()
    }

    // MARK: - Create

    func create(
        name: String,
        symbolName: String,
        colorHex: String
    ) throws {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw CategoryManagerError.emptyName }

        let existing = try context.fetch(FetchDescriptor<TransactionCategory>())
        guard !existing.contains(where: {
            $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame
        }) else {
            throw CategoryManagerError.duplicateName
        }

        let category = TransactionCategory(
            name: trimmedName,
            symbolName: symbolName,
            colorHex: colorHex
        )
        context.insert(category)
        try journal?.saved(category)
        try context.save()
    }

    // MARK: - Favourites

    func setFavourite(_ isFavourite: Bool, for category: TransactionCategory) throws {
        if isFavourite && !category.isFavourite {
            let categories = try context.fetch(FetchDescriptor<TransactionCategory>())
            let favouriteCount = categories.filter(\.isFavourite).count
            guard favouriteCount < 4 else {
                throw CategoryManagerError.tooManyFavourites
            }
            category.favouriteOrder = (categories
                .filter(\.isFavourite)
                .map(\.favouriteOrder)
                .max() ?? -1) + 1
        }

        category.isFavourite = isFavourite
        try journal?.saved(category)
        try context.save()
    }

    // MARK: - Delete

    /// Does nothing if the category has already gone, say on another device.
    func delete(id: UUID) throws {
        let descriptor = FetchDescriptor<TransactionCategory>(
            predicate: #Predicate { $0.id == id }
        )
        guard let category = try context.fetch(descriptor).first else { return }
        try delete(category)
    }

    func delete(_ category: TransactionCategory) throws {
        guard !category.isPermanent else {
            throw CategoryManagerError.permanentCategory
        }

        let otherDescriptor = FetchDescriptor<TransactionCategory>(
            predicate: #Predicate { $0.isPermanent }
        )
        guard let other = try context.fetch(otherDescriptor).first else {
            throw CategoryManagerError.otherCategoryMissing
        }

        let categoryID = category.id
        let legacyCategory = SpendingCategory.allCases.first {
            $0.rawValue.caseInsensitiveCompare(category.name) == .orderedSame
        }

        // Include any older records that still have no categoryID but retain
        // the matching built-in enum value. Custom categories only match by ID.
        let allTransactions = try context.fetch(FetchDescriptor<WalletTransaction>())
        let transactions = allTransactions.filter { transaction in
            if transaction.categoryID == categoryID { return true }
            guard transaction.categoryID == nil,
                  let legacyCategory else { return false }
            return transaction.category == legacyCategory
        }

        let allRules = try context.fetch(FetchDescriptor<RecurringTransaction>())
        let rules = allRules.filter { rule in
            if rule.categoryID == categoryID { return true }
            guard rule.categoryID == nil,
                  let legacyCategory else { return false }
            return rule.category == legacyCategory
        }

        // Keep all financial records. Only reassign their category to Other.
        for transaction in transactions {
            transaction.categoryID = other.id
            transaction.category = .other
            try journal?.markPending(SyncKey(.transaction, transaction.id))
        }

        for rule in rules {
            rule.categoryID = other.id
            rule.category = .other
            try journal?.markPending(SyncKey(.rule, rule.id))
        }

        try journal?.deleted(SyncKey(.category, categoryID))
        context.delete(category)
        try context.save()
    }
}

enum CategoryManagerError: LocalizedError {
    case emptyName
    case duplicateName
    case tooManyFavourites
    case permanentCategory
    case otherCategoryMissing

    var errorDescription: String? {
        switch self {
        case .emptyName:
            return "Enter a category name."
        case .duplicateName:
            return "A category with that name already exists."
        case .tooManyFavourites:
            return "You can select up to four favourite categories."
        case .permanentCategory:
            return "Other cannot be deleted."
        case .otherCategoryMissing:
            return "The Other category could not be found."
        }
    }
}
