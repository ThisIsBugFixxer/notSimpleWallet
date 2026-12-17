//import SwiftUI
//import SwiftData
//
//private enum AppSection: Hashable {
//    case dashboard
//    case transactions
//    case recurringTransactions
//    case budgets
//}
//
//struct AppRootView: View {
//    
//    let walletManager: WalletManager
//    let transactionManager: TransactionManager
//    let recurringTransactionManager: RecurringTransactionManager
//    let cacheManager: CacheManager
//    
//    @Query(sort: \Wallet.createdAt)
//    private var wallets: [Wallet]
//    
//    @State private var selectedWalletID: UUID?
//    @State private var selectedSection: AppSection = .dashboard
//    
//    @State private var isMacSidebarCollapsed = false
//    
//    @State private var showAddTransaction = false
//    @State private var showSettings = false
//    
//    @State private var showRefreshError = false
//    @State private var refreshErrorMessage = ""
//    
//    
//#if os(iOS)
//    
//    @State private var iOSColumnVisibility: NavigationSplitViewVisibility = .detailOnly
//    @State private var isCompactSidebarPresented = false
//#endif
//    
//#if os(iOS)
//    @Environment(\.horizontalSizeClass)
//    private var horizontalSizeClass
//#endif
//    
//    // MARK: - Active Wallet
//    
//    private var activeWallet: Wallet? {
//        
//        if let selectedWalletID,
//           let selectedWallet = wallets.first(
//            where: { $0.id == selectedWalletID }
//           ) {
//            return selectedWallet
//        }
//        
//        return wallets.first(where: { $0.isDefault })
//        ?? wallets.first
//    }
//    
//    // MARK: - Main View
//    
//    var body: some View {
//        
//        Group {
//            
//#if os(macOS)
//            macOSLayout
//#else
//            adaptiveLayout
//#endif
//        }
//        
//        // MARK: - Add Transaction Sheet
//        
//        .sheet(isPresented: $showAddTransaction) {
//            NavigationStack {
//                AddEditTransactionView(
//                    transactionManager: transactionManager,
//                    recurringTransactionManager: recurringTransactionManager,
//                    initialWalletID: activeWallet?.id
//                )
//            }
//        }
//        
//        // MARK: - Settings Sheet
//        
//        .sheet(isPresented: $showSettings) {
//            NavigationStack {
//                WalletManagementView(
//                    walletManager: walletManager,
//                    selectedWalletID: $selectedWalletID
//                )
//                .toolbar {
//                    ToolbarItem(placement: .confirmationAction) {
//                        Button("Done") {
//                            showSettings = false                       }
//                    }
//                }
//            }
//        }
//        
//        // MARK: - Automatic Budget Refresh
//        
//        .task(id: wallets.map(\.id)) {
//            refreshAllBudgets()
//        }
//        
//        // MARK: - Refresh Error
//        
//        .alert(
//            "Budget Refresh Failed",
//            isPresented: $showRefreshError
//        ) {
//            Button("OK", role: .cancel) { }
//        } message: {
//            Text(refreshErrorMessage)
//        }
//    }
//    
//    // =====================================================
//    // MARK: - macOS Layout
//    // =====================================================
//    
//#if os(macOS)
//    
//    private var macOSLayout: some View {
//        
