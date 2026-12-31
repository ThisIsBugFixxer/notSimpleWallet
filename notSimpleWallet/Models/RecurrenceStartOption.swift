import Foundation

enum RecurrenceStartOption: String, CaseIterable, Identifiable {
    case currentPeriod
    case nextPeriod

    var id: String { rawValue }

    func title(for frequency: Frequency) -> String {
        switch frequency.rawValue.lowercased() {
        case "daily", "day":
            return self == .currentPeriod ? "Today" : "Tomorrow"
        case "weekly", "week":
            return self == .currentPeriod ? "This week" : "Next week"
        case "monthly", "month":
            return self == .currentPeriod ? "This month" : "Next month"
        case "yearly", "year":
            return self == .currentPeriod ? "This year" : "Next year"
        default:
            return self == .currentPeriod ? "Current period" : "Next period"
        }
    }
}
