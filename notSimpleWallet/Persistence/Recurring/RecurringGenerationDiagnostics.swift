import Foundation

@MainActor
enum RecurringGenerationDiagnostics {
    private static var pendingMessages: [String] = []

    static func record(_ message: String) {
        pendingMessages.append(message)
    }

    static func consume() -> String? {
        guard !pendingMessages.isEmpty else { return nil }
        let message = pendingMessages.joined(separator: "\n\n")
        pendingMessages.removeAll()
        return message
    }
}
