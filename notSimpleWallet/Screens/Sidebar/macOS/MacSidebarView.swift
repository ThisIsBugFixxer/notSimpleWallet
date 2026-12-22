#if os(macOS)

import SwiftUI

/// macOS sidebar: wallet selector, section buttons, add transaction and settings.
struct MacSidebarView: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Binding var isCollapsed: Bool

    @Environment(AppRouter.self) private var router

    var body: some View {

        VStack(spacing: 12) {

            // Sidebar Header
            HStack {

                if !isCollapsed {
                    Text("CustomWallet")
                        .font(.headline)
                }

                Spacer(minLength: 0)

                Button {

                    withAnimation(.easeInOut(duration: 0.2)) {
                        isCollapsed.toggle()
                    }

                } label: {

                    Image(
                        systemName: isCollapsed
                        ? "sidebar.right"
                        : "sidebar.left"
                    )
                    .font(.title3)
                }
                .buttonStyle(.plain)
                .help(
                    isCollapsed
                    ? "Expand Sidebar"
                    : "Collapse Sidebar"
                )
            }
            .frame(height: 36)

            // Wallet Selector
            walletMenu

            Divider()

            // Main Navigation
            ForEach(AppSection.allCases, id: \.self) { section in
                navigationButton(section)
            }

            Spacer()

            // Add Transaction
            Button {
                router.showAddTransaction = true
            } label: {

                Group {
                    if isCollapsed {
                        Image(systemName: "plus")
                    } else {
                        Label(
                            "Add Transaction",
                            systemImage: "plus.circle.fill"
                        )
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 42)
            }
            .buttonStyle(.borderedProminent)
            .help("Add Transaction")

            // Settings
            Button {
                router.showSettings = true
            } label: {

                Group {
                    if isCollapsed {
                        Image(systemName: "gearshape")
                            .frame(maxWidth: .infinity)
                    } else {
                        Label(
                            "Settings",
                            systemImage: "gearshape"
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(height: 42)
            }
            .buttonStyle(.plain)
            .help("Settings")
        }
        .padding(12)
        .frame(
            width: isCollapsed ? 76 : 250)
        .frame(
            maxHeight: .infinity
        )
        .background(.regularMaterial)
    }

    // MARK: Wallet Selector

    private var walletMenu: some View {

        Menu {

            ForEach(wallets, id: \.id) { wallet in

                Button {
                    router.selectedWalletID = wallet.id
                } label: {

                    if activeWallet?.id == wallet.id {

                        Label(
                            wallet.name,
                            systemImage: "checkmark"
                        )

                    } else {

                        Text(wallet.name)
                    }
                }
            }

        } label: {

            Group {

                if isCollapsed {

                    Image(systemName: "wallet.bifold")
                        .font(.title2)
                        .frame(maxWidth: .infinity)

                } else {

                    VStack(alignment: .leading, spacing: 4) {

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
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(10)
            .frame(minHeight: 42)
            .background(
                Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 10)
            )
        }
        .buttonStyle(.plain)
        .help("Select Wallet")
    }

    // MARK: Navigation Button

    private func navigationButton(_ section: AppSection) -> some View {

        Button {

            router.selectedSection = section

        } label: {

            Group {

                if isCollapsed {

                    Image(systemName: section.systemImage)
                        .frame(maxWidth: .infinity)

                } else {

                    Label(section.title, systemImage: section.systemImage)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, isCollapsed ? 0 : 12)
            .background(
                router.selectedSection == section
                ? Color.accentColor.opacity(0.15)
                : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
        }
        .buttonStyle(.plain)
        .help(section.title)
    }
}

#endif
