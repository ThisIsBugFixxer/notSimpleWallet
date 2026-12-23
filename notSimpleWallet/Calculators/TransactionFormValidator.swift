import Foundation

/// Values that passed form validation and are ready to save.
struct ValidatedTransactionInput {
    let amount: Decimal
    let walletID: UUID
    let category: TransactionCategory
}

enum TransactionFormError: LocalizedError {
    case invalidAmount
    case invalidWallet
    case missingCategory
    case recurringRuleNotEditable

    var errorDescription: String? {
        switch self {
        case .invalidAmount:
            return "Enter a valid positive amount."
        case .invalidWallet:
            return "Please select a valid wallet."
        case .missingCategory:
            return "Please choose a category."
        case .recurringRuleNotEditable:
            return "Recurring rules cannot be edited. Delete the rule and create a new one."
        }
    }
}

/// Validates the add / edit transaction form. Pure: no UI and no database access.
enum TransactionFormValidator {

    static func validate(
        amountText: String,
        selectedWalletID: UUID?,
        wallets: [Wallet],
        category: TransactionCategory?,
        locale: Locale = .current
    ) throws -> ValidatedTransactionInput {

        guard let amount = MoneyFormatter.amount(from: amountText, locale: locale),
              amount > 0 else {
            throw TransactionFormError.invalidAmount
        }

        guard let walletID = selectedWalletID,
              wallets.contains(where: { $0.id == walletID }) else {
            throw TransactionFormError.invalidWallet
        }

        guard let category else {
            throw TransactionFormError.missingCategory
        }

        return ValidatedTransactionInput(
            amount: amount,
            walletID: walletID,
            category: category
        )
    }
}
