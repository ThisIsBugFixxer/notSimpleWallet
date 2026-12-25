import Foundation
import CryptoKit

/// The rules for combining changes from several devices. Plain values only.
enum SyncMergeCalculator {

    enum Decision: Equatable {
        case applyRemote
        case keepLocal
    }

    /// The timestamp of a recurring payment nobody has touched, so that any
    /// edit or deletion beats it.
    static let untouched = Date.distantPast

    /// The newest action wins, whether it is an edit or a deletion.
    /// On a tie the server's copy wins, so all devices agree.
    static func decide(localUpdatedAt: Date?, remoteUpdatedAt: Date) -> Decision {
        guard let localUpdatedAt else { return .applyRemote }
        return localUpdatedAt > remoteUpdatedAt ? .keepLocal : .applyRemote
    }

    /// Every device gives the same occurrence of a rule the same ID, so two
    /// devices generating it produce one record.
    static func occurrenceID(ruleID: UUID, date: Date, calendar: Calendar) -> UUID {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let day = gregorian.dateComponents([.year, .month, .day], from: date)
        let seed = "\(ruleID.uuidString)|\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"

        let b = Array(SHA256.hash(data: Data(seed.utf8)))
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    /// Whether deleting a rule also removes one of its payments.
    static func removesOccurrence(
        dated date: Date,
        updatedAt: Date?,
        ruleDeletedAt: Date
    ) -> Bool {
        updatedAt == untouched && date > ruleDeletedAt
    }

    /// Which of two same-named categories survives. It depends only on IDs, so
    /// every device picks the same one. Built-in IDs sort first.
    static func survivingCategory(among ids: [UUID]) -> UUID? {
        ids.min { $0.uuidString < $1.uuidString }
    }

    /// Where records of a missing category should move: along the chain of
    /// replacements, or to Other. Nil if the category exists, or isn't known
    /// to be deleted, as it may still be on its way.
    static func replacementCategory(
        for id: UUID,
        existing: Set<UUID>,
        deleted: [UUID: UUID?],
        other: UUID?
    ) -> UUID? {
        var current = id
        var seen: Set<UUID> = []

        while !existing.contains(current) {
            guard seen.insert(current).inserted,
                  let replacement = deleted[current],
                  let next = replacement ?? other else { return nil }
            current = next
        }
        return current == id ? nil : current
    }

    /// The favourites beyond the limit, after combining devices.
    static func excessFavourites(
        _ favourites: [(id: UUID, order: Int)],
        limit: Int = 4
    ) -> Set<UUID> {
        let sorted = favourites.sorted {
            ($0.order, $0.id.uuidString) < ($1.order, $1.id.uuidString)
        }
        return Set(sorted.dropFirst(limit).map(\.id))
    }

    /// The default wallet to keep when more than one claims to be it.
    static func survivingDefault(
        among wallets: [(id: UUID, updatedAt: Date)]
    ) -> UUID? {
        wallets.max {
            ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString)
        }?.id
    }
}
