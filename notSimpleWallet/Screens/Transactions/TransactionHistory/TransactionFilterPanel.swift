import SwiftUI

/// Search, totals, category chart and filter controls for the Transactions
/// screen. The screen owns the filter state; this view edits it through bindings.
struct TransactionFilterPanel: View {
    let compact: Bool
    let figures: TransactionHistoryFigures
    let currencyCode: String

    @Binding var searchText: String
    let isSearchFocused: FocusState<Bool>.Binding
    @Binding var periodMode: TransactionPeriodMode
    @Binding var customStart: Date
    @Binding var customEnd: Date
    @Binding var selectedCategoryIDs: Set<UUID>
    @Binding var transactionType: TransactionTypeFilter
    @Binding var origin: TransactionOriginFilter
    @Binding var sort: TransactionSort

    let onReset: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Filters")
                        .font(.title2.weight(.bold))
                    Spacer()
                    Button("Reset", action: onReset)
                        .font(.subheadline.weight(.semibold))
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("Search")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search transactions", text: $searchText)
                            .textFieldStyle(.plain)
                            .focused(isSearchFocused)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(11)
                    .background(.background, in: RoundedRectangle(cornerRadius: 11))
                }

                HStack(spacing: 10) {
                    metric("Spent", amount: figures.expenseTotal, tint: .primary)
                    metric("Income", amount: figures.incomeTotal, tint: .green)

                    SummaryMetricCard(
                        title: "Matches",
                        value: "\(figures.transactions.count)",
                        caption: "transactions"
                    )
                }

                filterSection("PERIOD") {
                    FilterChips(options: TransactionPeriodMode.allCases, selection: $periodMode)
                    if periodMode == .custom {
                        DatePicker("Start date", selection: $customStart, displayedComponents: .date)
                        DatePicker("End date", selection: $customEnd, displayedComponents: .date)
                    }
                }

                SpendingBreakdownCard(
                    categoryTotals: figures.categoryTotals,
                    totalExpenses: figures.expenseTotal,
                    currencyCode: currencyCode,
                    donutDiameter: compact ? 96 : 120,
                    selectedCategoryIDs: selectedCategoryIDs,
                    onCategoryTap: { category in
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if selectedCategoryIDs.contains(category.id) {
                                selectedCategoryIDs.remove(category.id)
                            } else {
                                selectedCategoryIDs.insert(category.id)
                            }
                        }
                    },
                    totalTitle: selectedCategoryIDs.isEmpty
                        ? "Total spending"
                        : "Selected category spending",
                    displayedTotal: figures.expenseTotal
                )
                .frame(minHeight: 0)

                filterSection("TYPE") {
                    FilterChips(options: TransactionTypeFilter.allCases, selection: $transactionType)
                }

                filterSection("ORIGIN") {
                    FilterChips(options: TransactionOriginFilter.allCases, selection: $origin)
                }

                filterSection("SORT BY") {
                    FilterChips(options: TransactionSort.allCases, selection: $sort)
                }
            }
            .padding(compact ? 16 : 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.surfaceGrouped)
    }

    private func metric(_ title: String, amount: Decimal, tint: Color) -> some View {
        SummaryMetricCard(
            title: title,
            value: MoneyFormatter.wholeAmount(amount, currencyCode: currencyCode),
            caption: periodMode == .all ? "all time" : "selected period",
            tint: tint
        )
    }

    private func filterSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                    .font(.caption.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            content()
        }
    }
}
