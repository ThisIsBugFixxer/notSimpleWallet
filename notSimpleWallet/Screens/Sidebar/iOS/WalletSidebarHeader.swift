#if os(iOS)

import SwiftUI

/// Wallet selector shown at the top of the iOS sidebars.
struct WalletSidebarHeader: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Environment(AppRouter.self) private var router

    var body: some View {

        Menu {

            ForEach(wallets, id: \.id) { wallet in

                Button {
                    router.selectedWalletID = wallet.id
                } label: {

                    if activeWallet?.id == wallet.id {

                        Label(
                            "\(wallet.name) · \(wallet.currencyCode.rawValue.uppercased())",
                            systemImage: "checkmark"
                        )

                    } else {

                        Text(
                            "\(wallet.name) · \(wallet.currencyCode.rawValue.uppercased())"
                        )
                    }
                }
            }

        } label: {

            HStack(spacing: 12) {

                Image(systemName: "wallet.bifold")
                    .font(.title2)

                VStack(alignment: .leading, spacing: 3) {

                    Text(activeWallet?.name ?? "Select Wallet")
                        .font(.headline)
                        .lineLimit(1)

                    Text(
                        activeWallet?.currencyCode.rawValue.uppercased()
                            ?? "No wallet selected"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }
}

#endif
