import SwiftUI

// MARK: - Settings Home

struct AppSettingsView: View {

    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
#if os(iOS)
    @AppStorage("addTransactionPanelPosition") private var addTransactionPanelPosition = "right"
#endif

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

#if os(iOS)
                Section("Add Transaction Panel") {
                    Picker("Position", selection: $addTransactionPanelPosition) {
                        Text("Left").tag("left")
                        Text("Middle").tag("centre")
                        Text("Right").tag("right")

                    }
                    .pickerStyle(.segmented)
                }
#endif
            }
#if os(iOS)
            .listStyle(.insetGrouped)
#endif
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
#if os(macOS)
        // A macOS sheet has no intrinsic size, so give the list room to show.
        .frame(minWidth: 480, minHeight: 420)
#endif
    }
}
