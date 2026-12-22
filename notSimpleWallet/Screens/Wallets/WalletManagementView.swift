
import SwiftUI
import SwiftData

struct WalletManagementView: View {

    // MARK: - Properties

    @Environment(AppDependencies.self) private var dependencies
    private var walletManager: WalletManager { dependencies.walletManager }

    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]

    @Binding var selectedWalletID: UUID?

    @State private var walletPendingDeletion: Wallet?
    @State private var showDeleteConfirmation = false
    @State private var showAddWallet = false
    
    @State private var walletToEdit: Wallet?

    @State private var errorMessage: String?

    // MARK: - Active Wallet

    private var activeWalletID: UUID? {

        selectedWalletID
            ?? wallets.first(where: { $0.isDefault })?.id
            ?? wallets.first?.id
    }

    // MARK: - Main View

    var body: some View {

        List {
            
            Section("Your Wallets") {

                ForEach(wallets) { wallet in

                    HStack(spacing: 12) {

                        // Select wallet

                        Button {
                            selectedWalletID = wallet.id
                        } label: {

                            WalletManagementRow(
                                wallet: wallet,
                                isSelected: activeWalletID == wallet.id
                            )
                        }
                        .buttonStyle(.plain)

                        Spacer(minLength: 0)

                        // Wallet actions

                        Menu {

                            // Edit Wallet
                            Button {
                                walletToEdit = wallet
                            } label: {
                                Label("Edit Wallet", systemImage: "pencil")
                            }
                            
                            if !wallet.isDefault {
                                

                                Button {
                                    setDefaultWallet(wallet)
                                } label: {
                                    Label(
                                        "Set as Default",
                                        systemImage: "star"
                                    )
                                }
                            }

                            Button(role: .destructive) {

                                walletPendingDeletion = wallet
                                showDeleteConfirmation = true

                            } label: {

                                Label(
                                    "Delete Wallet",
                                    systemImage: "trash"
                                )
                            }

                        } label: {

                            Image(systemName: "ellipsis")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 36, height: 44)
                                .contentShape(Rectangle())
                              
                        }
                        

                    }
                }
            }
        }
        .navigationTitle("Wallets")
#if os(macOS)
        // Toolbar items of pushed screens are not shown inside a macOS sheet.
        .safeAreaInset(edge: .bottom) {
            Button {
                showAddWallet = true
            } label: {
                Label("Add Wallet", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddWallet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                }
                .accessibilityLabel("Add Wallet")
            }
        }
        .sheet(isPresented: $showAddWallet) {

            NavigationStack {
                WalletSetupView()
            }
            .macSheetSize()
        }
        
        
        .sheet(item: $walletToEdit) { wallet in
            NavigationStack {
                WalletEditView(
                    wallet: wallet
                )
            }
            .macSheetSize()
        }



        // MARK: - Delete Confirmation

        .confirmationDialog(
            "Delete Wallet?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {

            Button("Delete", role: .destructive) {
                deletePendingWallet()
            }

            Button("Cancel", role: .cancel) {
                walletPendingDeletion = nil
            }

        } message: {

            Text(
                "This wallet will be deleted permanently. " +
                "Wallets containing transactions or fixed commitments " +
                "cannot be deleted."
            )
        }

        // MARK: - Error Alert

        .alert(
            "Wallet Action Failed",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {

            Button("OK", role: .cancel) {
                errorMessage = nil
            }

        } message: {

            Text(errorMessage ?? "An unexpected error occurred.")
        }
    }

    // MARK: - Set Default Wallet

    private func setDefaultWallet(_ wallet: Wallet) {

        do {

            try walletManager.setDefaultWallet(wallet)

        } catch {

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Delete Wallet

    private func deletePendingWallet() {

        guard let wallet = walletPendingDeletion else {
            return
        }

        do {

            try walletManager.deleteWallet(wallet)

            // Switch to another wallet if the deleted
            // wallet was currently selected.

            if selectedWalletID == wallet.id {

                selectedWalletID = wallets.first(
                    where: { $0.id != wallet.id }
                )?.id
            }

            walletPendingDeletion = nil

        } catch {

            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Wallet Row

private struct WalletManagementRow: View {

    let wallet: Wallet
    let isSelected: Bool

    var body: some View {

        HStack(spacing: 15) {

            Image(systemName: "wallet.bifold")
                .font(.title2)
                .foregroundStyle(.blue)
                .frame(width: 45, height: 45)
                .background(.blue.opacity(0.1))
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )

            VStack(alignment: .leading, spacing: 5) {

                HStack(spacing: 8) {

                    Text(wallet.name)
                        .font(.headline)

                    if wallet.isDefault {

                        Text("DEFAULT")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.orange)
                    }
                }

                Text(wallet.currencyCode.displayValue)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(
                    wallet.budgetAmount.formatted(
                        .currency(
                            code: wallet.currencyCode.rawValue
                        )
                    )
                )
                .font(.subheadline)
                .fontWeight(.medium)

                Text(
                    "Period starts on day \(wallet.periodStartDay)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if isSelected {

                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

