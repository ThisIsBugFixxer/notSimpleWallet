

import SwiftUI

import SwiftData

import Charts

struct DashboardView: View {

    let wallet: Wallet

    @Environment(AppDependencies.self) private var dependencies
    private var cacheManager: CacheManager { dependencies.cacheManager }

    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \WalletTransaction.date, order: .reverse)

    private var allTransactions: [WalletTransaction]

    // Live category records are the source of names, symbols and colours.
    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @Query(sort: \BudgetSummary.periodStartDate, order: .reverse)

    private var allBudgetSummaries: [BudgetSummary]

    @State private var showRefreshError = false
    @State private var refreshErrorMessage = ""
    @State private var selectedSpendingCategoryID: UUID?

    // MARK: - Dashboard Figures

    // All calculations live in DashboardCalculator.
    private var figures: DashboardFigures {
        DashboardCalculator.figures(
            wallet: wallet,
            transactions: allTransactions,
            categories: categories,
            budgetSummaries: allBudgetSummaries
        )
    }

    private var currentSummary: BudgetSummary? { figures.summary }
    private var currentPeriodLabel: String { figures.periodLabel }
    private var budgetAmount: Decimal { figures.budgetAmount }
    private var totalExpenses: Decimal { figures.totalExpenses }
    private var totalIncome: Decimal { figures.totalIncome }
    private var remainingBudget: Decimal { figures.remainingBudget }
    private var usageRatio: Double { figures.usageRatio }
    private var usagePercentage: Int { figures.usagePercentage }
    private var categoryTotals: [CategoryTotal] { figures.categoryTotals }
    private var recentTransactions: [WalletTransaction] { figures.recentTransactions }
    private var selectedSpendingCategory: CategoryTotal? {
        categoryTotals.first { $0.category.id == selectedSpendingCategoryID }
    }

    private var currencyCode: String { wallet.currencyCode.rawValue }

    private func toggleSpendingCategory(_ category: TransactionCategory) {
        withAnimation(.easeInOut(duration: 0.18)) {
            selectedSpendingCategoryID = selectedSpendingCategoryID == category.id
                ? nil
                : category.id
        }
    }

    // MARK: - Main View

    var body: some View {

        GeometryReader { geometry in

            let columnCount = geometry.size.width >= 900 ? 2 : 1

            let columns = Array(

                repeating: GridItem(

                    .flexible(),

                    spacing: 20,

                    alignment: .top

                ),

                count: columnCount

            )

            ScrollView {

                VStack(alignment: .leading, spacing: 24) {

                    // Dashboard Header

                    VStack(alignment: .leading, spacing: 6) {

//                        Text("Dashboard")

//                            .font(.largeTitle)

//                            .fontWeight(.bold)

                        Text("\(wallet.name) · \(currentPeriodLabel)")

                            .font(.subheadline)

                            .foregroundStyle(.secondary)

                    }

                    // Main Widgets

                    LazyVGrid(

                        columns: columns,

                        alignment: .leading,

                        spacing: 20

                    ) {

                        BudgetOverviewCard(
                            periodLabel: currentPeriodLabel,
                            currencyCode: currencyCode,
                            budgetAmount: budgetAmount,
                            totalExpenses: totalExpenses,
                            totalIncome: totalIncome,
                            remainingBudget: remainingBudget,
                            usageRatio: usageRatio,
                            usagePercentage: usagePercentage
                        )

                        SpendingBreakdownCard(
                            categoryTotals: categoryTotals,
                            totalExpenses: totalExpenses,
                            currencyCode: currencyCode,
                            donutDiameter: geometry.size.width < 600 ? 112 : 165,
                            selectedCategoryIDs: selectedSpendingCategory.map {
                                Set([$0.category.id])
                            } ?? [],
                            onCategoryTap: toggleSpendingCategory,
                            totalTitle: selectedSpendingCategory.map {
                                "\($0.category.name) spending"
                            } ?? "Total spending",
                            displayedTotal: selectedSpendingCategory?.amount
                        )

                    }

                    // Recent Transactions

                    RecentTransactionsCard(
                        transactions: recentTransactions,
                        categories: categories,
                        currencyCode: currencyCode
                    )

                }

                .padding(.horizontal, 24)

                .padding(.vertical, 24)

                .frame(maxWidth: .infinity, alignment: .leading)

            }

            .background(.background)

        }

        .navigationTitle("Dashboard")
        .onChange(of: wallet.id) { _, _ in
            selectedSpendingCategoryID = nil
        }
        .onChange(of: categoryTotals.map(\.id)) { _, validIDs in
            if let selectedSpendingCategoryID,
               !validIDs.contains(selectedSpendingCategoryID) {
                self.selectedSpendingCategoryID = nil
            }
        }

        // Refresh when the wallet is displayed.

        .task(id: wallet.id) {

            refreshBudget()

        }

        // Refresh when the app becomes active again.

        .onChange(of: scenePhase) { _, newPhase in

            if newPhase == .active {

                refreshBudget()

            }

        }

        // Refresh when another screen invalidates the budget.

        .onChange(of: currentSummary?.isDirty) { _, isDirty in

            if isDirty == true {

                refreshBudget()

            }

        }

        .alert(

            "Budget Refresh Failed",

            isPresented: $showRefreshError

        ) {

            Button("OK", role: .cancel) { }

        } message: {

            Text(refreshErrorMessage)

        }

    }

    // MARK: - Refresh Budget

    private func refreshBudget() {

        do {

            _ = try cacheManager.budgetSummary(

                for: wallet

            )

        } catch {

            refreshErrorMessage = error.localizedDescription

            showRefreshError = true

        }

    }

}
