import SwiftUI

// MARK: - Settings Home

struct AppSettingsView: View {

    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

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
