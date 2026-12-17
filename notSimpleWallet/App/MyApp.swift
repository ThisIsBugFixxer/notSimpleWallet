
import SwiftUI
import SwiftData

@main
struct MyApp: App {

    // Store DataManager for the lifetime of the app.
    private let dataManager: DataManager

    // Initialise the database when the app starts.
    init() {
        do {
            self.dataManager = try DataManager()
        } catch {
            fatalError("Database initialisation failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(
                walletManager: dataManager.walletManager,
                transactionManager: dataManager.transactionManager,
                recurringTransactionManager: dataManager.recurringTransactionManager,
                cacheManager: dataManager.cacheManager
            )
        }
        .modelContainer(dataManager.modelContainer)
    }
}

