import Foundation

enum SpendingCategory: String, CaseIterable, Identifiable, Codable {

    case food = "Food"
    case transport = "Transport"
    case shopping = "Shopping"
    case bills = "Bills"
    case entertainment = "Entertainment"
    case other = "Other"

    var id: String {
        rawValue
    }
}
