import Foundation
import Observation
import SwiftData

/// Central place where the database and every manager are created.
///
/// Created once in `MyApp` and passed down with `.environment(dependencies)`.
/// Views read it with `@Environment(AppDependencies.self)` instead of
/// receiving managers through their initialisers or creating their own.
@MainActor
@Observable
final class AppDependencies {

    let modelContainer: ModelContainer

    let walletManager: WalletManager
    let transactionManager: TransactionManager
    let recurringTransactionManager: RecurringTransactionManager
    let categoryManager: CategoryManager
    let cacheManager: CacheManager

    init(inMemory: Bool = false) throws {

        // Register database models
        let schema = Schema([
            Wallet.self,
            WalletTransaction.self,
            RecurringTransaction.self,
            BudgetSummary.self,
            TransactionCategory.self
        ])

        // Configure database storage
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )

        // Initialise database
        let container = try ModelContainer(
            for: schema,
            configurations: [configuration]
        )

        // Shared database context
        let context = container.mainContext

        // Initialise CacheManager
        let cacheManager = CacheManager(
            context: context
        )

        self.modelContainer = container
        self.cacheManager = cacheManager

        self.walletManager = WalletManager(
            context: context,
            cacheManager: cacheManager
        )

        self.transactionManager = TransactionManager(
            context: context,
            cacheManager: cacheManager
        )

        self.recurringTransactionManager = RecurringTransactionManager(
            context: context,
            cacheManager: cacheManager
        )

        self.categoryManager = CategoryManager(
            context: context
        )
    }
}
