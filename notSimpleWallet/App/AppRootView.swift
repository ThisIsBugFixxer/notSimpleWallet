import SwiftUI
import SwiftData

/// Root of the app. Owns navigation state, app-level sheets and the
/// automatic budget refresh, and hands layout to the platform views.
struct AppRootView: View {

    @Environment(AppDependencies.self) private var dependencies

    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]

    @State private var router = AppRouter()

    @State private var showRefreshError = false
    @State private var refreshErrorMessage = ""
    @State private var refreshErrorTitle = "Budget Refresh Failed"

    private var activeWallet: Wallet? {
        router.activeWallet(in: wallets)
    }

    // MARK: - Main View

    var body: some View {

        Group {

            if dependencies.cloudSync.isRemovingData {
                ProgressView("Updating from iCloud")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PlatformRootLayout(
                    wallets: wallets,
                    activeWallet: activeWallet
                )
            }
        }

        // MARK: - Add Transaction Sheet

        .sheet(isPresented: $router.showAddTransaction) {
            NavigationStack {
                AddEditTransactionView(
                    initialWalletID: activeWallet?.id
                )
            }
        }

        // MARK: - Settings Sheet

        .sheet(isPresented: $router.showSettings) {
            AppSettingsView()
        }

        // MARK: - Seed And Migrate Transaction Categories

        .task {
            do {
                try dependencies.categoryManager.seedDefaultsAndMigrate()
            } catch {
                refreshErrorTitle = "Category Setup Failed"
                refreshErrorMessage = "Could not prepare categories: \(error.localizedDescription)"
                showRefreshError = true
            }
        }

        // MARK: - iCloud Sync

        .task {
            dependencies.startSync()
        }
        .onChange(of: dependencies.cloudSync.isRemovingData) { _, isRemoving in
            guard isRemoving else { return }
            router.showAddTransaction = false
            router.showSettings = false
        }
        .alert(
            "Wallet Restored",
            isPresented: Binding(
                get: { dependencies.cloudSync.notice != nil },
                set: { if !$0 { dependencies.cloudSync.notice = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(dependencies.cloudSync.notice ?? "")
        }

        // MARK: - Automatic Budget Refresh

        .task(id: wallets.map(\.id)) {
            refreshAllBudgets()
        }

        // MARK: - Refresh Error

        .alert(
            refreshErrorTitle,
            isPresented: $showRefreshError
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(refreshErrorMessage)
        }

        // MARK: - Widget

        .modifier(WidgetSync(wallets: wallets))
        .onOpenURL { url in
            router.open(url, wallets: wallets)
        }
        // Reuse the open window rather than making a new one.
        .handlesExternalEvents(
            preferring: [AddTransactionLink.host],
            allowing: ["*"]
        )

        // Navigation state for every screen below.
        .environment(router)
    }

    // MARK: - Automatic Budget Refresh

    private func refreshAllBudgets() {

        // Prepare categories before budget refresh can generate recurring
        // transactions that need to copy their category IDs.
        do {
            try dependencies.categoryManager.seedDefaultsAndMigrate()
        } catch {
            refreshErrorTitle = "Category Setup Failed"
            refreshErrorMessage = "Could not prepare categories: \(error.localizedDescription)"
            showRefreshError = true
            return
        }

        for wallet in wallets {

            do {

                _ = try dependencies.cacheManager.refreshBudget(
                    for: wallet
                )

            } catch {

                refreshErrorTitle = "Budget Refresh Failed"
                refreshErrorMessage =
                    "Could not refresh \(wallet.name): \(error.localizedDescription)"

                showRefreshError = true
                break
            }
        }

        // Show all duplicate-recovery details in one developer diagnostic popup.
        if let diagnostics = RecurringGenerationDiagnostics.consume() {
            if showRefreshError {
                refreshErrorMessage += "\n\nRecurring Transaction Diagnostics:\n\n\(diagnostics)"
            } else {
                refreshErrorTitle = "Recurring Transaction Diagnostics"
                refreshErrorMessage = diagnostics
                showRefreshError = true
            }
        }
    }
}
