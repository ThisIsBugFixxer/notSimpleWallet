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
    let syncStore: SyncStore
    let cloudSync: CloudSyncEngine

    private let syncsWithICloud: Bool

    init(inMemory: Bool = false) throws {

        // Register database models
        let schema = Schema([
            Wallet.self,
            WalletTransaction.self,
            RecurringTransaction.self,
            BudgetSummary.self,
            TransactionCategory.self,
            SyncRecordState.self
        ])

        // Configure database storage
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            // `CloudSyncEngine` syncs. Without this, the iCloud entitlement
            // turns on SwiftData's own sync as well.
            cloudKitDatabase: .none
        )

        // Initialise database
        let container = try ModelContainer(
            for: schema,
            configurations: [configuration]
        )

        // Shared database context
        let context = container.mainContext

        let journal = SyncJournal(context: context)

        // Initialise CacheManager
        let cacheManager = CacheManager(
            context: context,
            journal: journal
        )

        self.modelContainer = container
        self.cacheManager = cacheManager

        self.walletManager = WalletManager(
            context: context,
            cacheManager: cacheManager,
            journal: journal
        )

        self.transactionManager = TransactionManager(
            context: context,
            cacheManager: cacheManager,
            journal: journal
        )

        self.recurringTransactionManager = RecurringTransactionManager(
            context: context,
            cacheManager: cacheManager,
            journal: journal
        )

        let categoryManager = CategoryManager(
            context: context,
            journal: journal
        )
        self.categoryManager = categoryManager

        let syncStore = SyncStore(
            context: context,
            journal: journal,
            cacheManager: cacheManager
        )
        self.syncStore = syncStore
        self.cloudSync = CloudSyncEngine(
            store: syncStore,
            categoryManager: categoryManager
        )
        self.syncsWithICloud = !inMemory
            // Test runs host the app, and must not touch iCloud.
            && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
    }

    func startSync() {
        if syncsWithICloud {
            cloudSync.start()
        }
    }
}
