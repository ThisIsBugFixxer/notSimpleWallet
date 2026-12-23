import SwiftUI

/// A wallet in the management list: icon, name, currency, budget and period day.
struct WalletManagementRow: View {

    let wallet: Wallet
    let isSelected: Bool

    var body: some View {

        HStack(spacing: 15) {

            Image(systemName: "wallet.bifold")
                .font(.title2)
                .foregroundStyle(.blue)
                .frame(width: 45, height: 45)
                .background(.blue.opacity(0.1))
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )

            VStack(alignment: .leading, spacing: 5) {

                HStack(spacing: 8) {

                    Text(wallet.name)
                        .font(.headline)

                    if wallet.isDefault {

                        Text("DEFAULT")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.orange)
                    }
                }

                Text(wallet.currencyCode.displayValue)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(
                    MoneyFormatter.fullAmount(
                        wallet.budgetAmount,
                        currencyCode: wallet.currencyCode.rawValue
                    )
                )
                .font(.subheadline)
                .fontWeight(.medium)

                Text(
                    "Period starts on day \(wallet.periodStartDay)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if isSelected {

                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

