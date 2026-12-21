
import SwiftUI
import SwiftData

private enum AppSection: Hashable {
    case dashboard
    case transactions
    case recurringTransactions
    case budgets
}

private enum AddTransactionPanelPosition: String {
    case right
    case left
    case centre

    var alignment: Alignment {
        switch self {
        case .right: .trailing
        case .left: .leading
        case .centre: .center
        }
    }
}
struct AppRootView: View {
    
    let walletManager: WalletManager
    let transactionManager: TransactionManager
    let recurringTransactionManager: RecurringTransactionManager
    let cacheManager: CacheManager

    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Wallet.createdAt)
    private var wallets: [Wallet]
    
    @State private var selectedWalletID: UUID?
    @State private var selectedSection: AppSection = .dashboard
    
    @State private var isMacSidebarCollapsed = false
    
    @State private var showAddTransaction = false
    @State private var showSettings = false
    
    @State private var showRefreshError = false
    @State private var refreshErrorMessage = ""
    @State private var refreshErrorTitle = "Budget Refresh Failed"
    
    
#if os(iOS)
    
    @State private var iOSColumnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var isCompactSidebarPresented = false
    @State private var showAddTransactionPanel = false

    @AppStorage("addTransactionPanelPosition")
    private var addTransactionPanelPosition = "right"

    private var panelPosition: AddTransactionPanelPosition {
        AddTransactionPanelPosition(rawValue: addTransactionPanelPosition) ?? .right
    }
#endif
    
#if os(iOS)
    @Environment(\.horizontalSizeClass)
    private var horizontalSizeClass
#endif
    
    // MARK: - Active Wallet
    
    private var activeWallet: Wallet? {
        
        if let selectedWalletID,
           let selectedWallet = wallets.first(
            where: { $0.id == selectedWalletID }
           ) {
            return selectedWallet
        }
        
        return wallets.first(where: { $0.isDefault })
        ?? wallets.first
    }
    
    // MARK: - Main View
    
    var body: some View {
        
        Group {
            
#if os(macOS)
            macOSLayout
#else
            adaptiveLayout
#endif
        }
        
        // MARK: - Add Transaction Sheet
        
        .sheet(isPresented: $showAddTransaction) {
            NavigationStack {
                AddEditTransactionView(
                    transactionManager: transactionManager,
                    recurringTransactionManager: recurringTransactionManager,
                    initialWalletID: activeWallet?.id
                )
            }
        }
        
        // MARK: - Settings Sheet
        
        .sheet(isPresented: $showSettings) {
            AppSettingsView(
                walletManager: walletManager,
                selectedWalletID: $selectedWalletID
            )
        }

        // MARK: - Seed And Migrate Transaction Categories

        .task {
            do {
                try CategoryManager(context: modelContext).seedDefaultsAndMigrate()
            } catch {
                refreshErrorTitle = "Category Setup Failed"
                refreshErrorMessage = "Could not prepare categories: \(error.localizedDescription)"
                showRefreshError = true
            }
        }
        
        // MARK: - Automatic Budget Refresh
        
        .task(id: wallets.map(\.id)) {
            refreshAllBudgets()
        }
        
        // MARK: - Refresh Error
        
        .alert(
            refreshErrorTitle,
            isPresented: $showRefreshError
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(refreshErrorMessage)
        }
    }
    
    // =====================================================
    // MARK: - macOS Layout
    // =====================================================
    
#if os(macOS)
    
    private var macOSLayout: some View {
        
        HStack(spacing: 0) {
            
            macSidebar
            
            Divider()
            
            NavigationStack {
                macOSSelectedContent
                    .toolbar {
                        addTransactionToolbar
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: macOS Sidebar
    
    private var macSidebar: some View {
        
        VStack(spacing: 12) {
            
            // Sidebar Header
            HStack {
                
                if !isMacSidebarCollapsed {
                    Text("CustomWallet")
                        .font(.headline)
                }
                
                Spacer(minLength: 0)
                
                Button {
                    
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isMacSidebarCollapsed.toggle()
                    }
                    
                } label: {
                    
                    Image(
                        systemName: isMacSidebarCollapsed
                        ? "sidebar.right"
                        : "sidebar.left"
                    )
                    .font(.title3)
                }
                .buttonStyle(.plain)
                .help(
                    isMacSidebarCollapsed
                    ? "Expand Sidebar"
                    : "Collapse Sidebar"
                )
            }
            .frame(height: 36)
            
            // Wallet Selector
            macWalletMenu
            
            Divider()
            
            // Main Navigation
            macNavigationButton(
                "Dashboard",
                systemImage: "square.grid.2x2",
                section: .dashboard
            )
            
            macNavigationButton(
                "Transactions",
                systemImage: "list.bullet.rectangle",
                section: .transactions
            )
            macNavigationButton(
                "Recurring Transactions",
                systemImage: "repeat",
                section: .recurringTransactions
            )
            
            macNavigationButton(
                "Budgets",
                systemImage: "chart.pie",
                section: .budgets
            )
            
            Spacer()
            
            // Add Transaction
            Button {
                showAddTransaction = true
            } label: {
                
                Group {
                    if isMacSidebarCollapsed {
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
                showSettings = true
            } label: {
                
                Group {
                    if isMacSidebarCollapsed {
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
            width: isMacSidebarCollapsed ? 76 : 250)
        .frame(
            maxHeight: .infinity
        )
        .background(.regularMaterial)
    }
    
    // MARK: macOS Wallet Selector
    
    private var macWalletMenu: some View {
        
        Menu {
            
            ForEach(wallets, id: \.id) { wallet in
                
                Button {
                    selectedWalletID = wallet.id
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
                
                if isMacSidebarCollapsed {
                    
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
    
    // MARK: macOS Navigation Button
    
    private func macNavigationButton(
        _ title: String,
        systemImage: String,
        section: AppSection
    ) -> some View {
        
        Button {
            
            selectedSection = section
            
        } label: {
            
            Group {
                
                if isMacSidebarCollapsed {
                    
                    Image(systemName: systemImage)
                        .frame(maxWidth: .infinity)
                    
                } else {
                    
                    Label(title, systemImage: systemImage)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, isMacSidebarCollapsed ? 0 : 12)
            .background(
                selectedSection == section
                ? Color.accentColor.opacity(0.15)
                : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
        }
        .buttonStyle(.plain)
        .help(title)
    }
    
    // MARK: macOS Selected Content
    
    @ViewBuilder
    private var macOSSelectedContent: some View {
        
        if let wallet = activeWallet {
            
            switch selectedSection {
                
            case .dashboard:
                WalletCreatedView(
                    wallet: wallet,
                    cacheManager: cacheManager
                )
                
            case .transactions:
                TransactionHistoryView(
                    wallet: wallet,
                    transactionManager: transactionManager,
                    recurringTransactionManager: recurringTransactionManager
                )
                
            case .recurringTransactions:
                RecurringTransactionsView(
                    wallet: wallet,
                    recurringTransactionManager: recurringTransactionManager
                )
                
            case .budgets:
                BudgetTabView(
                    wallet: wallet,
                    cacheManager: cacheManager
                )
            }
            
        } else {
            
            WalletSetupView(
                walletManager: walletManager
            )
        }
    }
    
#endif
    
    // =====================================================
    // MARK: - iOS / iPadOS / Duo Layout
    // =====================================================
    
    
#if os(iOS)
    @ViewBuilder
    private var adaptiveLayout: some View {
        if horizontalSizeClass == .compact {
            compactLayout
        } else {
            regularLayout
        }
    }

    // MARK: - Compact Layout (Duo Closed)

    private var compactLayout: some View {

        ZStack(alignment: .leading) {

            NavigationStack {

                iosSelectedContent
                    .toolbar {

                        // Open / close overlay sidebar
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    isCompactSidebarPresented.toggle()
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
                                selectedSection = quickNavigation.section
                            } label: {
                                Image(systemName: quickNavigation.icon)
                                
                            }
                            .accessibilityLabel(quickNavigation.title)
                        }
                        .axisBehavior(.verticalPreferred)
                        .visibilityPriority(.high)

                        // Add transaction
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                showAddTransaction = true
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
            if isCompactSidebarPresented {

                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            isCompactSidebarPresented = false
                        }
                    }
                    .zIndex(1)

                compactSidebar
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }
        }
        .animation(
            .easeInOut(duration: 0.22),
            value: isCompactSidebarPresented
        )
    }

    // MARK: - Compact Sidebar

    
    private var compactSidebar: some View {

        VStack(spacing: 0) {

            // Header
            HStack {
                Text("CustomWallet")
                    .font(.headline)

                Spacer()

                Button {
                    withAnimation {
                        isCompactSidebarPresented = false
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
                activeWallet: activeWallet,
                selectedWalletID: $selectedWalletID
            )

            // Navigation Options
            List {
                Section {
                    sidebarNavigationButton(
                        "Dashboard",
                        systemImage: "square.grid.2x2",
                        section: .dashboard
                    )

                    sidebarNavigationButton(
                        "Transactions",
                        systemImage: "list.bullet.rectangle",
                        section: .transactions
                    )
                    sidebarNavigationButton(
                        "Recurring Transactions",
                        systemImage: "repeat",
                        section: .recurringTransactions
                    )

                    sidebarNavigationButton(
                        "Budgets",
                        systemImage: "chart.pie",
                        section: .budgets
                    )
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)

            // Settings
            Button {
                isCompactSidebarPresented = false
                showSettings = true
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


    // MARK: - Regular Layout (Duo Open / iPad)

    private var regularLayout: some View {
        
        GeometryReader { geometry in

            ZStack {

            
                    NavigationSplitView(
                                columnVisibility: $iOSColumnVisibility
                            ) {

                                List {

                                    Section {
                                        WalletSidebarHeader(
                                            wallets: wallets,
                                            activeWallet: activeWallet,
                                            selectedWalletID: $selectedWalletID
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

                                        sidebarNavigationButton(
                                            "Dashboard",
                                            systemImage: "square.grid.2x2",
                                            section: .dashboard
                                        )

                                        sidebarNavigationButton(
                                            "Transactions",
                                            systemImage: "list.bullet.rectangle",
                                            section: .transactions
                                        )
                                        sidebarNavigationButton(
                                            "Recurring Transactions",
                                            systemImage: "repeat",
                                            section: .recurringTransactions
                                        )

                                        sidebarNavigationButton(
                                            "Budgets",
                                            systemImage: "chart.pie",
                                            section: .budgets
                                        )
                                    }
                                }
                                .listStyle(.sidebar)
                                .navigationTitle("CustomWallet")
                                .safeAreaInset(edge: .bottom) {
                                    Button {
                                        showSettings = true
                                    } label: {
                                        Label("Settings", systemImage: "gearshape")
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                    }
                                    .buttonStyle(.plain)
                                    .background(.bar)
                                }
                } detail: {

                    NavigationStack {

                        iosSelectedContent
                            .toolbar {

                                ToolbarItem(placement: .topBarLeading) {
                                    Button {
                                        withAnimation {
                                            iOSColumnVisibility =
                                                iOSColumnVisibility == .detailOnly
                                                ? .all
                                                : .detailOnly
                                        }
                                    } label: {
                                        Image(systemName: "sidebar.left")
                                    }
                                    .accessibilityLabel("Toggle navigation")
                                }

                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        selectedSection = quickNavigation.section
                                    } label: {
                                        Image(systemName: quickNavigation.icon)
                                    }
                                    .accessibilityLabel(quickNavigation.title)
                                }

                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.22)) {
                                            showAddTransactionPanel = true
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

                if showAddTransactionPanel {

                    // Background overlay
                    Color.black.opacity(0.12)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation {
                                showAddTransactionPanel = false
                            }
                        }
                        .zIndex(1)

                    // Add Transaction panel
                    NavigationStack {
                        AddEditTransactionView(
                            transactionManager: transactionManager,
                            recurringTransactionManager: recurringTransactionManager,
                            initialWalletID: activeWallet?.id,
                            onClose: {
                                withAnimation {
                                    showAddTransactionPanel = false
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
                value: showAddTransactionPanel
            )
        
        }
    }

    // MARK: - Selected Content

    @ViewBuilder
    private var iosSelectedContent: some View {

        if let wallet = activeWallet {

            switch selectedSection {

            case .dashboard:
                WalletCreatedView(
                    wallet: wallet,
                    cacheManager: cacheManager
                )

            case .transactions:
                TransactionHistoryView(
                    wallet: wallet,
                    transactionManager: transactionManager,
                    recurringTransactionManager: recurringTransactionManager
                )
                
            case .recurringTransactions:
                RecurringTransactionsView(
                    wallet: wallet,
                    recurringTransactionManager: recurringTransactionManager
                )

            case .budgets:
                BudgetTabView(
                    wallet: wallet,
                    cacheManager: cacheManager
                )
            }

        } else {

            WalletSetupView(
                walletManager: walletManager
            )
        }
    }

    // MARK: - Sidebar Navigation Button

    private func sidebarNavigationButton(
        _ title: String,
        systemImage: String,
        section: AppSection
    ) -> some View {

        Button {

            selectedSection = section
            iOSColumnVisibility = .detailOnly

            withAnimation {
                isCompactSidebarPresented = false
            }

        } label: {

            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(
            selectedSection == section
                ? Color.accentColor.opacity(0.15)
                : Color.clear
        )
    }

    // MARK: - Quick Navigation

    private var quickNavigation: (
        title: String,
        icon: String,
        section: AppSection
    ) {

        switch selectedSection {

        case .dashboard:
            return ("Transactions", "list.bullet.rectangle", .transactions)

        case .transactions, .budgets, .recurringTransactions:
            return ("Dashboard", "square.grid.2x2", .dashboard)
        }
    }

#endif
    
    


    // =====================================================
    // MARK: - Shared Toolbar
    // =====================================================

    @ToolbarContentBuilder
    private var addTransactionToolbar: some ToolbarContent {

        ToolbarItem(placement: .primaryAction) {

            Button {
                showAddTransaction = true
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Add Transaction")
        }
    }

    // =====================================================
    // MARK: - Automatic Budget Refresh
    // =====================================================

    private func refreshAllBudgets() {

        // Prepare categories before budget refresh can generate recurring
        // transactions that need to copy their category IDs.
        do {
            try CategoryManager(context: modelContext).seedDefaultsAndMigrate()
        } catch {
            refreshErrorTitle = "Category Setup Failed"
            refreshErrorMessage = "Could not prepare categories: \(error.localizedDescription)"
            showRefreshError = true
            return
        }

        for wallet in wallets {

            do {

                _ = try cacheManager.refreshBudget(
                    for: wallet
                )

            } catch {

                refreshErrorTitle = "Budget Refresh Failed"
                refreshErrorMessage =
                    "Could not refresh \(wallet.name): \(error.localizedDescription)"

                showRefreshError = true
                break
            }
        }

        // Show all duplicate-recovery details in one developer diagnostic popup.
        if let diagnostics = RecurringGenerationDiagnostics.consume() {
            if showRefreshError {
                refreshErrorMessage += "\n\nRecurring Transaction Diagnostics:\n\n\(diagnostics)"
            } else {
                refreshErrorTitle = "Recurring Transaction Diagnostics"
                refreshErrorMessage = diagnostics
                showRefreshError = true
            }
        }
    }
}

// MARK: - iOS Wallet Sidebar Header

#if os(iOS)

private struct WalletSidebarHeader: View {

    let wallets: [Wallet]
    let activeWallet: Wallet?

    @Binding var selectedWalletID: UUID?

    var body: some View {

        Menu {

            ForEach(wallets, id: \.id) { wallet in

                Button {
                    selectedWalletID = wallet.id
                } label: {

                    if activeWallet?.id == wallet.id {

                        Label(
                            "\(wallet.name) · \(wallet.currencyCode.rawValue.uppercased())",
                            systemImage: "checkmark"
                        )

                    } else {

                        Text(
                            "\(wallet.name) · \(wallet.currencyCode.rawValue.uppercased())"
                        )
                    }
                }
            }

        } label: {

            HStack(spacing: 12) {

                Image(systemName: "wallet.bifold")
                    .font(.title2)

                VStack(alignment: .leading, spacing: 3) {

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

                Spacer()

                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }
}

#endif



// MARK: - Settings Home

private struct AppSettingsView: View {

    let walletManager: WalletManager
    @Binding var selectedWalletID: UUID?
    @Environment(\.dismiss) private var dismiss
#if os(iOS)
    @AppStorage("addTransactionPanelPosition") private var addTransactionPanelPosition = "right"
#endif

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        WalletManagementView(
                            walletManager: walletManager,
                            selectedWalletID: $selectedWalletID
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
    }
}
