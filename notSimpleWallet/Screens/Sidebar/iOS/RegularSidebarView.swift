#if os(iOS)

import SwiftUI

/// Sidebar column used by the regular iOS layout's split view.
struct RegularSidebarView: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?
    let layout: IOSLayoutState

    @Environment(AppRouter.self) private var router

    var body: some View {

        List {

            Section {
                WalletSidebarHeader(
                    wallets: wallets,
                    activeWallet: activeWallet
                )
                .listRowInsets(
                    EdgeInsets(
                        top: 8,
                        leading: 8,
                        bottom: 8,
                        trailing: 8
                    )
                )
            }

            Section {
                ForEach(AppSection.allCases, id: \.self) { section in
                    SidebarNavigationButton(
                        section: section,
                        layout: layout,
                        closesSidebarOnSelect: false
                    )
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("CustomWallet")
        .safeAreaInset(edge: .bottom) {
            Button {
                router.showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .background(.bar)
        }
    }
}

#endif
