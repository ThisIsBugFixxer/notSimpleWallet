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

    @State private var showError = false
    @State private var errorMessage = ""

    private var currentPeriod: BudgetPeriod? {

        BudgetPeriodCalculator.currentPeriod(
            containing: Date(),
            startDay: wallet.periodStartDay
        )
    }

    private var currentSummary: BudgetSummary? {

        guard let period = currentPeriod else {
            return nil
        }

        let startDate = Calendar.current.startOfDay(
            for: period.startDate
        )

        return allSummaries.first {
            $0.walletID == wallet.id &&
            $0.periodStartDate == startDate
        }
    }

    private var budgetAmount: Decimal {
        currentSummary?.budgetAmount ?? wallet.budgetAmount
    }

    private var expenses: Decimal {
        currentSummary?.totalExpenses ?? .zero
    }

    private var income: Decimal {
        currentSummary?.totalIncome ?? .zero
    }

    private var netSpending: Decimal {
        currentSummary?.netSpending ?? (expenses - income)
    }

    private var remainingBudget: Decimal {
        currentSummary?.remainingBudget ?? (budgetAmount - netSpending)
    }

    private var usageRatio: Double {

        guard budgetAmount > 0 else {
            return 0
        }

        return NSDecimalNumber(
            decimal: netSpending / budgetAmount
        ).doubleValue
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                VStack(alignment: .leading, spacing: 5) {

                    Text("Budget")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text(wallet.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Remaining budget
                VStack(alignment: .leading, spacing: 12) {

                    Text("Remaining Budget")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text(formattedMoney(remainingBudget))
                        .font(.system(
                            size: 40,
                            weight: .bold,
                            design: .rounded
                        ))
                        .foregroundStyle(
                            remainingBudget >= 0 ? Color.green : Color.red
                        )

                    ProgressView(
                        value: min(max(usageRatio, 0), 1)
                    )
                    .tint(remainingBudget >= 0 ? .green : .red)

                    HStack {

                        Text("\(Int((usageRatio * 100).rounded()))% used")

                        Spacer()

                        Text("Budget: \(formattedMoney(budgetAmount))")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    .regularMaterial,
                    in: RoundedRectangle(cornerRadius: 24)
                )

                // Financial figures
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 16),
                        GridItem(.flexible(), spacing: 16)
                    ],
                    spacing: 16
                ) {

                    metricCard(
                        title: "Total Expenses",
                        amount: expenses,
                        icon: "arrow.up.right",
                        color: .primary
                    )

                    metricCard(
                        title: "Total Income",
                        amount: income,
                        icon: "arrow.down.left",
                        color: .green
                    )

                    metricCard(
                        title: "Net Spending",
                        amount: netSpending,
                        icon: "chart.line.uptrend.xyaxis",
                        color: .primary
                    )

                    metricCard(
                        title: "Total Budget",
                        amount: budgetAmount,
                        icon: "wallet.bifold",
                        color: .primary
                    )
                }

                // Period information
                if let period = currentPeriod {

                    VStack(alignment: .leading, spacing: 8) {

                        Text("Financial Period")
                            .font(.headline)

                        LabeledContent(
                            "Starts",
                            value: period.startDate.formatted(
                                date: .long,
                                time: .omitted
                            )
                        )

                        LabeledContent(
                            "Ends",
                            value: period.endDate.formatted(
                                date: .long,
                                time: .omitted
                            )
                        )
                    }
                    .padding(20)
                    .background(
                        .regularMaterial,
                        in: RoundedRectangle(cornerRadius: 20)
                    )
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Budgets")

        .task(id: wallet.id) {
            refreshBudget()
        }

        .onChange(of: currentSummary?.isDirty) { _, isDirty in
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

    // MARK: - Metric Card

    private func metricCard(
        title: String,
        amount: Decimal,
        icon: String,
        color: Color
    ) -> some View {

        VStack(alignment: .leading, spacing: 12) {

            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(formattedMoney(amount))
                .font(.title2)
                .fontWeight(.bold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 125, alignment: .leading)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 20)
        )
    }

    // MARK: - Currency Formatting

    private func formattedMoney(_ amount: Decimal) -> String {

        amount.formatted(
            .currency(code: wallet.currencyCode.rawValue)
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
