#if os(iOS)

import SwiftUI

/// Regular iOS layout (iPad, Duo open) with a split view and a floating
/// Add Transaction panel.
struct IOSRegularLayout: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?
    @Bindable var layout: IOSLayoutState

    @Environment(AppRouter.self) private var router

    @AppStorage("addTransactionPanelPosition")
    private var addTransactionPanelPosition = "right"

    private var panelPosition: AddTransactionPanelPosition {
        AddTransactionPanelPosition(rawValue: addTransactionPanelPosition) ?? .right
    }

    var body: some View {

        let quickNavigation = router.selectedSection.quickNavigationTarget

        GeometryReader { geometry in

            ZStack {

                NavigationSplitView(
                    columnVisibility: $layout.columnVisibility
                ) {

                    RegularSidebarView(
                        wallets: wallets,
                        activeWallet: activeWallet,
                        layout: layout
                    )

                } detail: {

                    NavigationStack {

                        SelectedSectionView(activeWallet: activeWallet)
                            .toolbar {

//                                ToolbarItem(placement: .topBarLeading) {
//                                    Button {
//                                        withAnimation {
//                                            layout.columnVisibility =
//                                                layout.columnVisibility == .detailOnly
//                                                ? .all
//                                                : .detailOnly
//                                        }
//                                    } label: {
//                                        Image(systemName: "sidebar.left")
//                                    }
//                                    .accessibilityLabel("Toggle navigation")
//                                }

                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        router.selectedSection = quickNavigation
                                    } label: {
                                        Image(systemName: quickNavigation.systemImage)
                                    }
                                    .accessibilityLabel(quickNavigation.title)
                                }

                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.22)) {
                                            layout.showAddTransactionPanel = true
                                        }
                                    } label: {
                                        Image(systemName: "plus")
                                            .font(.title2.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(10)
                                            .background(.blue, in: Circle())
                                    }
                                    .accessibilityLabel("Add Transaction")
                                }
                            }
                    }
                }
                .navigationSplitViewStyle(.balanced)

                if layout.showAddTransactionPanel {

                    // Background overlay
                    Color.black.opacity(0.12)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation {
                                layout.showAddTransactionPanel = false
                            }
                        }
                        .zIndex(1)

                    // Add Transaction panel
                    NavigationStack {
                        AddEditTransactionView(
                            initialWalletID: activeWallet?.id,
                            onClose: {
                                withAnimation {
                                    layout.showAddTransactionPanel = false
                                }
                            }
                        )
                    }
                    .frame(
                        width: min(440, geometry.size.width - 24),
                        height: max(320, geometry.size.height - 24)
                    )
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(radius: 12)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: panelPosition.alignment
                    )
                    .padding(12)
                    .zIndex(2)
                }
            }
            .animation(
                .easeInOut(duration: 0.22),
                value: layout.showAddTransactionPanel
            )

        }
    }
}

#endif
