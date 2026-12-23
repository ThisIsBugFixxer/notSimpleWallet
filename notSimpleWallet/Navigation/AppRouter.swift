import Foundation
import Observation

/// Navigation state shared by every screen: which wallet and section are
/// selected, and which app-level sheets are open. Contains no layout code.
@MainActor
@Observable
final class AppRouter {

    var selectedWalletID: UUID?
    var selectedSection: AppSection = .dashboard

    var showAddTransaction = false
    var showSettings = false
    /// Requests that the Transactions screen opens its filter panel and focuses Search.
    var showTransactionSearch = false

    /// The selected wallet, falling back to the default wallet, then the first.
    func activeWallet(in wallets: [Wallet]) -> Wallet? {

        if let selectedWalletID,
           let selectedWallet = wallets.first(
            where: { $0.id == selectedWalletID }
           ) {
            return selectedWallet
        }

        return wallets.first(where: { $0.isDefault })
            ?? wallets.first
    }
}
