#if os(macOS)

import SwiftUI

/// macOS root layout: collapsible sidebar next to the selected screen.
struct MacRootLayout: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Environment(AppRouter.self) private var router

    @State private var isSidebarCollapsed = false

    var body: some View {

        HStack(spacing: 0) {

            MacSidebarView(
                wallets: wallets,
                activeWallet: activeWallet,
                isCollapsed: $isSidebarCollapsed
            )

            Divider()

            NavigationStack {
                SelectedSectionView(activeWallet: activeWallet)
                    .toolbar {
                        addTransactionToolbar
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: router.addTransactionRequested, initial: true) { _, requested in
            guard requested else { return }
            router.addTransactionRequested = false
            router.showAddTransaction = true
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var addTransactionToolbar: some ToolbarContent {

        ToolbarItem(placement: .primaryAction) {

            Button {
                router.showAddTransaction = true
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Add Transaction")
        }
    }
}

#endif
