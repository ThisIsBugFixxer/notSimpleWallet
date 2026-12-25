import Foundation

/// A plain copy of a wallet's values, for screens that can outlive the wallet
/// when another device deletes it. See `TransactionSnapshot`.
struct WalletSnapshot: Identifiable {
    let id: UUID
    let name: String
    let currencyCode: Currency
    let budgetAmount: Decimal
    let periodStartDay: Int

    init(_ wallet: Wallet) {
        id = wallet.id
        name = wallet.name
        currencyCode = wallet.currencyCode
        budgetAmount = wallet.budgetAmount
        periodStartDay = wallet.periodStartDay
    }
}
