import SwiftData

extension ModelContext {

    /// Applies a group of changes and saves them together with a normal
    /// `save()`, rolling everything back if the save fails.
    ///
    /// Used instead of `transaction(block:)` because views using `@Query`
    /// were not refreshed after changes saved that way.
    func saveChanges(_ changes: () -> Void) throws {
        changes()

        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
