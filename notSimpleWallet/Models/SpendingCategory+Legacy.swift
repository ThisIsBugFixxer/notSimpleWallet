import Foundation

extension SpendingCategory {
    static func legacyValue(for categoryName: String) -> SpendingCategory {
        allCases.first {
            $0.rawValue.caseInsensitiveCompare(categoryName) == .orderedSame
        } ?? .other
    }
}
