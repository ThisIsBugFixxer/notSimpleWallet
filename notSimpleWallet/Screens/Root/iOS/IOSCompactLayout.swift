#if os(iOS)

import SwiftUI

/// Compact iOS layout (iPhone, Duo closed) with an overlay sidebar.
struct IOSCompactLayout: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?
    let layout: IOSLayoutState

    @Environment(AppRouter.self) private var router

    var body: some View {

        let quickNavigation = router.selectedSection.quickNavigationTarget

        ZStack(alignment: .leading) {

            NavigationStack {

                SelectedSectionView(activeWallet: activeWallet)
                    .toolbar {

                        // Open / close overlay sidebar
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    layout.isCompactSidebarPresented.toggle()
                                }
                            } label: {
                                Image(systemName: "sidebar.left")
                            }
                            .accessibilityLabel("Toggle navigation")
                        }
                        .axisBehavior(.verticalPreferred)
                        .visibilityPriority(.high)

                        // Dashboard / Transactions
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                router.selectedSection = quickNavigation
                            } label: {
                                Image(systemName: quickNavigation.systemImage)

                            }
                            .accessibilityLabel(quickNavigation.title)
                        }
                        .axisBehavior(.verticalPreferred)
                        .visibilityPriority(.high)

                        // Search is only available while the Transactions screen is selected.
                        if router.selectedSection == .transactions {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    router.showTransactionSearch = true
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                }
                                .accessibilityLabel("Search transactions")
                            }
                            .axisBehavior(.verticalPreferred)
                            .visibilityPriority(.high)
                        }

                        // Add transaction
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                router.showAddTransaction = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.title2.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(10)
                                    .background(.blue, in: Circle())
                            }
                            .accessibilityLabel("Add Transaction")
                            .foregroundColor(.blue)
                        }
                        .axisBehavior(.verticalPreferred)
                        .visibilityPriority(.high)
                    }
            }

            // Sidebar overlay
            if layout.isCompactSidebarPresented {

                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            layout.isCompactSidebarPresented = false
                        }
                    }
                    .zIndex(1)

                CompactSidebarView(
                    wallets: wallets,
                    activeWallet: activeWallet,
                    layout: layout
                )
                .transition(.move(edge: .leading))
                .zIndex(2)
            }
        }
        .animation(
            .easeInOut(duration: 0.22),
            value: layout.isCompactSidebarPresented
        )
    }
}

#endif
