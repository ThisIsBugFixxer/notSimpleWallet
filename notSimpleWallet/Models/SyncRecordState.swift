import Foundation
import SwiftData

/// Sync bookkeeping for one record. It stays on this device.
///
/// It outlives the record it describes, so a deletion keeps its time and can
/// be compared with edits made on other devices.
@Model
final class SyncRecordState {
    var recordName: String
    var isPending: Bool = false
    var deletedAt: Date? = nil
    /// A wallet deletion from another device that is applied once the fetch ends.
    var deferredDeletionAt: Date? = nil
    /// For a duplicate category, the category that replaced it.
    var mergedInto: UUID? = nil
    /// CloudKit's own fields for the last version seen on the server.
    var systemFields: Data? = nil

    init(recordName: String) {
        self.recordName = recordName
    }
}
