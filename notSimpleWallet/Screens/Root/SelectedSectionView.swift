import SwiftUI

/// Shows the screen for the selected section, or wallet setup if there is no wallet.
struct SelectedSectionView: View {

    let activeWallet: Wallet?

    @Environment(AppRouter.self) private var router

    var body: some View {

        if let wallet = activeWallet {

            switch router.selectedSection {

            case .dashboard:
                WalletCreatedView(
                    wallet: wallet
                )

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
            }

        } else {

            WalletSetupView()
        }
    }
}
