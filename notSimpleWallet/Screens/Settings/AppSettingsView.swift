import SwiftUI
import SwiftData

// MARK: - Settings Home

struct AppSettingsView: View {

    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]

    var body: some View {
        @Bindable var router = router

        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        WalletManagementView(
                            selectedWalletID: $router.selectedWalletID
                        )
                    } label: {
                        Label("Wallet", systemImage: "wallet.bifold")
                    }

                    NavigationLink {
                        CategoryManagementView()
                    } label: {
                        Label("Categories", systemImage: "tag")
                    }
                }

                if let wallet = router.activeWallet(in: wallets) {
                    WalletDataSection(wallet: WalletSnapshot(wallet))
                }

                PlatformSettingsSections()
            }
            .insetGroupedListOnIOS()
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .macSheetSize()
    }
}
