
import Foundation
import SwiftData

@MainActor
final class DataManager {

    let modelContainer: ModelContainer

    var context: ModelContext {
        modelContainer.mainContext
    }

    let walletManager: WalletManager
    let transactionManager: TransactionManager
    let recurringTransactionManager: RecurringTransactionManager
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

        // Store shared instances
        self.modelContainer = container
        self.cacheManager = cacheManager

        // Initialise WalletManager
        self.walletManager = WalletManager(
            context: context
        )

        // Initialise TransactionManager
        self.transactionManager = TransactionManager(
            context: context,
            cacheManager: cacheManager
        )

        // Initialise RecurringTransactionManager
        self.recurringTransactionManager = RecurringTransactionManager(
            context: context,
            cacheManager: cacheManager
        )
    }
}

