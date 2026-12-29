import Foundation

/// The main areas of the app.
enum AppSection: String, CaseIterable, Hashable {
    case dashboard
    case transactions
    case recurringTransactions
    case budgets

    var title: String {
        switch self {
        case .dashboard: "Dashboard"
        case .transactions: "Transactions"
        case .recurringTransactions: "Recurring Transactions"
        case .budgets: "Detail Analysis"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .transactions: "list.bullet.rectangle"
        case .recurringTransactions: "repeat"
        case .budgets: "chart.pie"
        }
    }

    /// Where the quick-navigation toolbar button on iOS goes from this section.
    var quickNavigationTarget: AppSection {
        self == .dashboard ? .transactions : .dashboard
    }
}
