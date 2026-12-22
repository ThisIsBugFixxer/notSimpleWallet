

import SwiftUI

import SwiftData

import Charts



struct WalletCreatedView: View {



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

    private func categoryName(for transaction: WalletTransaction) -> String {
        DashboardCalculator.categoryName(for: transaction, categories: categories)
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



                        budgetOverviewCard



                        spendingBreakdownCard(
                            donutDiameter: geometry.size.width < 600 ? 112 : 165
                        )

                    }



                    // Recent Transactions

                    recentTransactionsCard

                }

                .padding(.horizontal, 24)

                .padding(.vertical, 24)

                .frame(maxWidth: .infinity, alignment: .leading)

            }

            .background(.background)

        }

        .navigationTitle("Dashboard")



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



    // MARK: - Budget Overview Widget



    private var budgetOverviewCard: some View {



        VStack(alignment: .leading, spacing: 20) {



            HStack {



                Text("Budget Overview")

                    .font(.headline)



                Spacer()



                Text(currentPeriodLabel)

                    .font(.caption)

                    .foregroundStyle(.secondary)

            }



            VStack(alignment: .leading, spacing: 5) {



                Text("Remaining budget")

                    .font(.subheadline)

                    .foregroundStyle(.secondary)



                Text(formattedMoney(remainingBudget))

                    .font(.system(size: 38, weight: .bold, design: .rounded))

                    .foregroundStyle(

                        remainingBudget >= 0 ? Color.green : Color.red

                    )

                    .contentTransition(.numericText())

            }



            VStack(alignment: .leading, spacing: 8) {



                HStack {



                    Text("Net budget used")

                        .font(.subheadline)



                    Spacer()



                    Text("\(usagePercentage)%")

                        .font(.subheadline)

                        .fontWeight(.semibold)

                }



                ProgressView(

                    value: min(max(usageRatio, 0), 1)

                )

                .tint(remainingBudget >= 0 ? .green : .red)

            }



            Divider()



            HStack(alignment: .top, spacing: 8) {
                budgetMetric(title: "Total budget", amount: budgetAmount, color: .primary)
                budgetMetric(title: "Expenses", amount: totalExpenses, color: .primary)
                budgetMetric(title: "Income", amount: totalIncome, color: .green)
            }



        }

        .padding(24)

        .frame(maxWidth: .infinity, minHeight: 290, alignment: .topLeading)

        .background(

            .regularMaterial,

            in: RoundedRectangle(cornerRadius: 24)

        )

        .overlay {

            RoundedRectangle(cornerRadius: 24)

                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)

        }

    }



    // MARK: - Spending Breakdown Widget



    private func spendingBreakdownCard(donutDiameter: CGFloat) -> some View {



        VStack(alignment: .leading, spacing: 18) {



            Text("Spending Breakdown")

                .font(.headline)



            HStack(alignment: .center, spacing: donutDiameter < 140 ? 12 : 20) {



                // Donut Chart

                ZStack {



                    if categoryTotals.isEmpty {



                        Circle()

                            .stroke(

                                Color.secondary.opacity(0.15),

                                lineWidth: max(16, donutDiameter * 0.15)

                            )

                            .frame(width: donutDiameter, height: donutDiameter)



                        VStack(spacing: 3) {



                            Text(formattedMoney(.zero))

                                .font(.headline)



                            Text("Spent")

                                .font(.caption)

                                .foregroundStyle(.secondary)

                        }



                    } else {



                        Chart {



                            ForEach(categoryTotals) { item in



                                SectorMark(

                                    angle: .value(

                                        "Spending",

                                        item.doubleAmount

                                    ),

                                    innerRadius: .ratio(0.65),

                                    angularInset: 2

                                )

                                .foregroundStyle(

                                    item.category.displayColor

                                )

                            }

                        }

                        .chartLegend(.hidden)

                        .frame(width: donutDiameter, height: donutDiameter)

                    }

                }



                // Category Legend

                VStack(alignment: .leading, spacing: 12) {



                    if categoryTotals.isEmpty {



                        Text("No expenses recorded in this period.")

                            .font(.subheadline)

                            .foregroundStyle(.secondary)



                    } else {



                        ForEach(categoryTotals) { item in



                            HStack(spacing: 8) {



                                Circle()

                                    .fill(

                                        item.category.displayColor

                                    )

                                    .frame(width: 9, height: 9)



                                Text(item.category.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .layoutPriority(1)

                                Spacer(minLength: 4)

                                Text(formattedMoney(item.amount))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)

                            }

                        }

                    }

                }

                .frame(maxWidth: .infinity)

            }



            Divider()



            HStack {



                Text("Total spending")



                    .font(.subheadline)

                    .foregroundStyle(.secondary)



                Spacer()



                Text(formattedMoney(totalExpenses))

                    .font(.title3)

                    .fontWeight(.bold)

            }

        }

        .padding(24)

        .frame(maxWidth: .infinity, minHeight: 290, alignment: .topLeading)

        .background(

            .regularMaterial,

            in: RoundedRectangle(cornerRadius: 24)

        )

        .overlay {

            RoundedRectangle(cornerRadius: 24)

                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)

        }

    }



    // MARK: - Recent Transactions Widget



    private var recentTransactionsCard: some View {



        VStack(alignment: .leading, spacing: 16) {



            HStack {



                Text("Recent Transactions")

                    .font(.headline)



                Spacer()



                Text("Current period")

                    .font(.caption)

                    .foregroundStyle(.secondary)

            }



            if recentTransactions.isEmpty {



                ContentUnavailableView(

                    "No Transactions",

                    systemImage: "tray",

                    description: Text(

                        "Your transactions will appear here."

                    )

                )

                .frame(minHeight: 160)



            } else {



                ForEach(recentTransactions, id: \.id) { transaction in



                    dashboardTransactionRow(transaction)



                    if transaction.id != recentTransactions.last?.id {

                        Divider()

                    }

                }

            }

        }

        .padding(24)

        .frame(maxWidth: .infinity, alignment: .leading)

        .background(

            .regularMaterial,

            in: RoundedRectangle(cornerRadius: 24)

        )

        .overlay {

            RoundedRectangle(cornerRadius: 24)

                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)

        }

    }



    // MARK: - Budget Metric



    private func budgetMetric(

        title: String,

        amount: Decimal,

        color: Color

    ) -> some View {



        VStack(alignment: .leading, spacing: 5) {



            Text(title)

                .font(.caption)

                .foregroundStyle(.secondary)



            Text(formattedMoney(amount))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

    }



    // MARK: - Transaction Row



    private func dashboardTransactionRow(

        _ transaction: WalletTransaction

    ) -> some View {



        let isIncome = transaction.amount > 0



        let absoluteAmount = isIncome

            ? transaction.amount

            : -transaction.amount



        let resolvedCategoryName = categoryName(for: transaction)

        let transactionTitle = transaction.note.isEmpty
            ? resolvedCategoryName
            : transaction.note



        return HStack(spacing: 14) {



            Image(

                systemName: isIncome

                    ? "arrow.down.left"

                    : "arrow.up.right"

            )

            .font(.headline)

            .foregroundStyle(

                isIncome ? Color.green : Color.primary

            )

            .frame(width: 42, height: 42)

            .background(

                Color.secondary.opacity(0.09),

                in: RoundedRectangle(cornerRadius: 12)

            )



            VStack(alignment: .leading, spacing: 4) {



                Text(transactionTitle)

                    .font(.subheadline)

                    .fontWeight(.medium)

                    .lineLimit(1)



                HStack(spacing: 6) {



                    Text(resolvedCategoryName)



                    if transaction.origin == .recurring {

                        Text("· Recurring")

                    }



                    Text("·")



                    Text(

                        transaction.date.formatted(

                            date: .abbreviated,

                            time: .omitted

                        )

                    )

                }

                .font(.caption)

                .foregroundStyle(.secondary)

            }



            Spacer()



            Text(

                "\(isIncome ? "+" : "−")\(formattedMoney(absoluteAmount))"

            )

            .font(.subheadline)

            .fontWeight(.semibold)

            .foregroundStyle(

                isIncome ? Color.green : Color.primary

            )

            .monospacedDigit()

        }

        .padding(.vertical, 5)

    }



    // MARK: - Currency Formatting

    private func formattedMoney(_ amount: Decimal) -> String {
        MoneyFormatter.wholeAmount(amount, currencyCode: wallet.currencyCode.rawValue)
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
