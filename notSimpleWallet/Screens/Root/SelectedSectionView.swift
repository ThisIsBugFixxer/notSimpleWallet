import SwiftUI

/// Shows the screen for the selected section, or wallet setup if there is no wallet.
struct SelectedSectionView: View {

    let activeWallet: Wallet?

    @Environment(AppRouter.self) private var router
    @Environment(AppDependencies.self) private var dependencies

    var body: some View {

        // Changes whenever the budget was recalculated after a data change,
        // so the figure screens are rebuilt and read the new values.
        let budgetRevision = dependencies.cacheManager.revision

        if let wallet = activeWallet {

            switch router.selectedSection {

            case .dashboard:
                DashboardView(
                    wallet: wallet
                )
                .id(budgetRevision)

            case .transactions:
                TransactionHistoryView(
                    wallet: wallet
                )

            case .recurringTransactions:
                RecurringTransactionsView(
                    wallet: wallet
                )

            case .budgets:
                BudgetTabView(
                    wallet: wallet
                )
                .id(budgetRevision)
            }

        } else {

            WalletSetupView()
        }
    }
}
