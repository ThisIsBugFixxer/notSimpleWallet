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

    /// Set by the widget's link. The root layout opens its own Add
    /// Transaction screen and clears it.
    var addTransactionRequested = false

    func open(_ url: URL, wallets: [Wallet]) {
        guard AddTransactionLink.matches(url), !wallets.isEmpty else { return }

        if let walletID = AddTransactionLink.walletID(from: url),
           wallets.contains(where: { $0.id == walletID }) {
            selectedWalletID = walletID
        }

        showSettings = false
        addTransactionRequested = true
    }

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
