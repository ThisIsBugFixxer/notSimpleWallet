//
//  BudgetTabView.swift
//  notSimpleWallet
//
//  Created by Priyam Mehta on 14/12/2026.
//

import SwiftUI
import SwiftData

struct BudgetTabView: View {

    let wallet: Wallet
    @Environment(AppDependencies.self) private var dependencies
    private var cacheManager: CacheManager { dependencies.cacheManager }

    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \BudgetSummary.periodStartDate, order: .reverse)
    private var allSummaries: [BudgetSummary]

    @Query private var transactions: [WalletTransaction]
    @Query private var rules: [RecurringTransaction]
    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @State private var recurringMode: TransactionPeriodMode = .monthly
    @State private var recurringAnchor = Date()
    @State private var selectedCategoryID: UUID?
    @State private var contentWidth: CGFloat = 0

    @State private var showError = false
    @State private var errorMessage = ""

    // All calculations live in BudgetScreenCalculator.
    private var currentFigures: BudgetScreenFigures {
        BudgetScreenCalculator.figures(
            wallet: wallet,
            summaries: allSummaries
        )
    }

    private var currencyCode: String { wallet.currencyCode.rawValue }

    var body: some View {

        let figures = currentFigures

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                VStack(alignment: .leading, spacing: 5) {

                    Text("Detail Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text(wallet.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                RemainingBudgetCard(
                    currencyCode: currencyCode,
                    remainingBudget: figures.remainingBudget,
                    budgetAmount: figures.budgetAmount,
                    usageRatio: figures.usageRatio,
                    usagePercentage: figures.usagePercentage
                )

                // Financial figures
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 16),
                        GridItem(.flexible(), spacing: 16)
                    ],
                    spacing: 16
                ) {

                    BudgetMetricCard(
                        title: "Total Expenses",
                        amount: figures.expenses,
                        icon: "arrow.up.right",
                        color: .primary,
                        currencyCode: currencyCode
                    )

                    BudgetMetricCard(
                        title: "Total Income",
                        amount: figures.income,
                        icon: "arrow.down.left",
                        color: .green,
                        currencyCode: currencyCode
                    )

                    BudgetMetricCard(
                        title: "Net Spending",
                        amount: figures.netSpending,
                        icon: "chart.line.uptrend.xyaxis",
                        color: .primary,
                        currencyCode: currencyCode
                    )

                    BudgetMetricCard(
                        title: "Total Budget",
                        amount: figures.budgetAmount,
                        icon: "wallet.bifold",
                        color: .primary,
                        currencyCode: currencyCode
                    )
                }

                BudgetMetricCard(
                    title: "Spending (excluding recurring)",
                    amount: BudgetScreenCalculator.normalNetSpending(
                        wallet: wallet,
                        transactions: transactions
                    ),
                    icon: "cart",
                    color: .primary,
                    currencyCode: currencyCode
                )

                recurringCard

                // Period information
                if let period = figures.period {
                    FinancialPeriodCard(period: period)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        .navigationTitle("Detail Analysis")

        .task(id: wallet.id) {
            refreshBudget()
        }

        .onChange(of: figures.summary?.isDirty) { _, isDirty in
            if isDirty == true {
                refreshBudget()
            }
        }

        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                refreshBudget()
            }
        }

        .alert(
            "Budget Refresh Failed",
            isPresented: $showError
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Recurring Total

    private var recurringCard: some View {
        let figures = RecurringTotalCalculator.figures(
            wallet: wallet,
            transactions: transactions,
            rules: rules,
            categories: categories,
            mode: recurringMode,
            anchorDate: recurringAnchor
        )
        let selected = figures.categoryTotals.first { $0.id == selectedCategoryID }

        return SpendingBreakdownCard(
            categoryTotals: figures.categoryTotals,
            totalExpenses: figures.expenseTotal,
            currencyCode: currencyCode,
            donutDiameter: contentWidth < 600 ? 112 : 165,
            selectedCategoryIDs: selected.map { Set([$0.id]) } ?? [],
            onCategoryTap: { category in
                selectedCategoryID = selectedCategoryID == category.id ? nil : category.id
            },
            totalTitle: selected.map { "\($0.category.name) recurring" } ?? "Total recurring",
            displayedTotal: selected?.amount,
            title: "Recurring Transactions",
            header: AnyView(RecurringPeriodHeader(
                mode: $recurringMode,
                anchorDate: $recurringAnchor,
                period: figures.period,
                walletStartDay: wallet.periodStartDay
            ))
        )
    }

    // MARK: - Refresh Budget

    private func refreshBudget() {

        do {

            _ = try cacheManager.budgetSummary(
                for: wallet
            )

        } catch {

            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
