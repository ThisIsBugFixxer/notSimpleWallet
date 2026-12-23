#if os(iOS)

import SwiftUI

/// Overlay sidebar used by the compact iOS layout.
struct CompactSidebarView: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?
    let layout: IOSLayoutState

    @Environment(AppRouter.self) private var router

    var body: some View {

        VStack(spacing: 0) {

            // Header
            HStack {
                Text("CustomWallet")
                    .font(.headline)

                Spacer()

                Button {
                    withAnimation {
                        layout.isCompactSidebarPresented = false
                    }
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close navigation")
            }
            .padding()

            // Wallet Selector
            WalletSidebarHeader(
                wallets: wallets,
                activeWallet: activeWallet
            )

            // Navigation Options
            List {
                Section {
                    Button {
                        router.selectedSection = .transactions
                        router.showTransactionSearch = true
                        layout.isCompactSidebarPresented = false
                    } label: {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .accessibilityHint("Search transactions")
                }

                Section {
                    ForEach(AppSection.allCases, id: \.self) { section in
                        SidebarNavigationButton(
                            section: section,
                            layout: layout,
                            closesSidebarOnSelect: true
                        )
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)

            // Settings
            Button {
                layout.isCompactSidebarPresented = false
                router.showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .buttonStyle(.plain)
        }
        .frame(width: 290)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial)
        .shadow(radius: 8)
    }
}

#endif
