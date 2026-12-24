#if os(iOS)

import SwiftUI

/// iOS / iPadOS root: picks the compact or regular layout by size class.
struct IOSRootLayout: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Environment(AppRouter.self) private var router

    @State private var layout = IOSLayoutState()

    var body: some View {

        Group {
            if horizontalSizeClass == .compact {
                IOSCompactLayout(
                    wallets: wallets,
                    activeWallet: activeWallet,
                    layout: layout
                )
            } else {
                IOSRegularLayout(
                    wallets: wallets,
                    activeWallet: activeWallet,
                    layout: layout
                )
            }
        }
        .onChange(of: router.addTransactionRequested, initial: true) { _, requested in
            guard requested else { return }
            router.addTransactionRequested = false

            // Wide layouts use the floating panel, compact ones the sheet.
            if horizontalSizeClass == .compact {
                router.showAddTransaction = true
            } else if !router.showAddTransaction {
                layout.showAddTransactionPanel = true
            }
        }
    }
}

#endif
