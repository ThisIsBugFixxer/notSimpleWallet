#if os(iOS)

import SwiftUI

/// iOS / iPadOS root: picks the compact or regular layout by size class.
struct IOSRootLayout: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var layout = IOSLayoutState()

    var body: some View {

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
}

#endif
