import Foundation

// MARK: - Transaction Direction

enum TransactionDirection: String, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }
}
