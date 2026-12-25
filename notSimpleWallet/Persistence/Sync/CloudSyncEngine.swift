import CloudKit
import Foundation
import Observation
import OSLog
import SwiftData

/// Moves records between `SyncStore` and the user's private iCloud database.
@MainActor
@Observable
final class CloudSyncEngine: CKSyncEngineDelegate {

    static let containerID = "iCloud.com.priyammehta.notSimpleWallet"
    private static let stateKey = "cloudSyncEngineState"
    private static let zoneID = CKRecordZone.ID(zoneName: "Wallet")

    /// A message for the user, shown by the root view.
    var notice: String?
    /// True while wallets are being removed, so the root view can take down
    /// the screens that hold them.
    private(set) var isRemovingData = false

    @ObservationIgnored private let store: SyncStore
    @ObservationIgnored private let categoryManager: CategoryManager
    @ObservationIgnored private var engine: CKSyncEngine?
    @ObservationIgnored private var fetchFailed = false
    @ObservationIgnored private var saveObserver: (any NSObjectProtocol)?
    @ObservationIgnored private let log = Logger(
        subsystem: "com.priyammehta.notSimpleWallet",
        category: "CloudSync"
    )

    init(store: SyncStore, categoryManager: CategoryManager) {
        self.store = store
        self.categoryManager = categoryManager
    }

    func start() {
        guard engine == nil else { return }

        let saved = UserDefaults.standard.data(forKey: Self.stateKey).flatMap {
            try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0)
        }
        let configuration = CKSyncEngine.Configuration(
            database: CKContainer(identifier: Self.containerID).privateCloudDatabase,
            stateSerialization: saved,
            delegate: self
        )
        engine = CKSyncEngine(configuration)

        if saved == nil { saveZone() }

        // Upload after every save, whoever made it.
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.enqueuePending() }
        }

        perform { try store.trackUntrackedRecords() }
        enqueuePending()
    }

    private func saveZone() {
        engine?.state.add(pendingDatabaseChanges: [
            .saveZone(CKRecordZone(zoneID: Self.zoneID))
        ])
    }

    private func enqueuePending() {
        perform {
            enqueue(try store.pendingKeys())
        }
    }

    private func enqueue(_ keys: [SyncKey]) {
        engine?.state.add(pendingRecordZoneChanges: keys.map {
            .saveRecord(CKRecord.ID(recordName: $0.recordName, zoneID: Self.zoneID))
        })
    }

    private func perform(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            log.error("Sync failed: \(error.localizedDescription)")
        }
    }

    // MARK: - CKSyncEngineDelegate

    nonisolated func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        await handle(event)
    }

    nonisolated func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        // CloudKit accepts a few hundred records per request.
        let pending = Array(
            syncEngine.state.pendingRecordZoneChanges
                .filter { context.options.scope.contains($0) }
                .prefix(200)
        )
        let prepared = await records(for: pending)

        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) {
            prepared[$0]
        }
    }

    private func records(
        for changes: [CKSyncEngine.PendingRecordZoneChange]
    ) -> [CKRecord.ID: CKRecord] {
        var records: [CKRecord.ID: CKRecord] = [:]

        for change in changes {
            guard case .saveRecord(let recordID) = change else { continue }

            perform {
                guard let key = SyncKey(recordName: recordID.recordName),
                      let item = try store.item(for: key) else {
                    engine?.state.remove(pendingRecordZoneChanges: [change])
                    return
                }
                let fields = try store.systemFields(for: key)
                records[recordID] = record(for: item, id: recordID, systemFields: fields)
            }
        }
        return records
    }

    private func handle(_ event: CKSyncEngine.Event) async {
        switch event {
        case .stateUpdate(let update):
            if let data = try? JSONEncoder().encode(update.stateSerialization) {
                UserDefaults.standard.set(data, forKey: Self.stateKey)
            }

        case .accountChange(let change):
            await handleAccountChange(change)

        case .fetchedDatabaseChanges(let changes):
            for deletion in changes.deletions where deletion.zoneID == Self.zoneID {
                perform {
                    if deletion.reason == .encryptedDataReset {
                        saveZone()
                        try store.markEverythingPending()
                        enqueue(try store.pendingKeys())
                    } else {
                        try store.forgetCloudCopy()
                    }
                }
            }

        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications {
                perform { try receive(modification.record) }
            }
            perform { try store.save() }

        case .willFetchChanges:
            fetchFailed = false

        case .didFetchRecordZoneChanges(let result):
            if result.error != nil { fetchFailed = true }

        case .didFetchChanges:
            if !fetchFailed { await finishFetch() }

        case .sentRecordZoneChanges(let sent):
            handleSent(sent)

        default:
            break
        }
    }

    private func finishFetch() async {
        let removesWallets = (try? store.hasWalletDeletions()) == true

        await removingData(removesWallets) {
            perform {
                if let message = try store.finishFetch() {
                    notice = message
                }
            }
        }
        enqueuePending()
    }

    private func removingData(_ isRemoving: Bool, _ work: () -> Void) async {
        guard isRemoving else { return work() }

        isRemovingData = true
        // Give SwiftUI time to take down the screens before the records go.
        try? await Task.sleep(for: .milliseconds(300))
        work()
        isRemovingData = false
    }

    private func handleAccountChange(_ change: CKSyncEngine.Event.AccountChange) async {
        switch change.changeType {
        case .signIn:
            perform {
                saveZone()
                try store.markEverythingPending()
                enqueue(try store.pendingKeys())
            }

        case .signOut:
            await removingData(true) {
                perform { try removeAccountData() }
            }

        case .switchAccounts:
            await removingData(true) {
                perform {
                    try removeAccountData()
                    saveZone()
                    enqueue(try store.pendingKeys())
                }
            }

        @unknown default:
            break
        }
    }

    private func removeAccountData() throws {
        try store.removeAllData()
        try categoryManager.seedDefaultsAndMigrate()
    }

    private func handleSent(_ sent: CKSyncEngine.Event.SentRecordZoneChanges) {
        var retry: [SyncKey] = []
        var hadConflict = false

        for record in sent.savedRecords {
            perform {
                guard let key = SyncKey(recordName: record.recordID.recordName) else { return }
                try store.setSystemFields(encodedSystemFields(of: record), for: key)
                let updatedAt = item(from: record)?.updatedAt ?? .distantPast
                if try !store.confirmUpload(of: key, updatedAt: updatedAt) {
                    retry.append(key)
                }
            }
        }

        for failure in sent.failedRecordSaves {
            guard let key = SyncKey(recordName: failure.record.recordID.recordName) else { continue }

            perform {
                switch failure.error.code {
                case .serverRecordChanged:
                    // Compare timestamps. A newer local version is sent again.
                    guard let server = failure.error.serverRecord else { return }
                    try receive(server)
                    hadConflict = true

                case .zoneNotFound, .userDeletedZone:
                    // The server has nothing, so a record on its own would
                    // arrive without its wallet or category.
                    saveZone()
                    try store.markEverythingPending()
                    retry += try store.pendingKeys()

                case .unknownItem:
                    try store.setSystemFields(nil, for: key)
                    retry.append(key)

                default:
                    // The engine retries network and rate limit errors itself.
                    log.error("Upload failed: \(failure.error.localizedDescription)")
                }
            }
        }

        perform { try store.save() }
        enqueue(retry)
        // The conflict may be only part of what changed, so fetch the rest
        // before settling it. Not awaited: the engine is waiting on us.
        if hadConflict, let engine {
            enqueuePending()
            Task.detached { try? await engine.fetchChanges() }
        }
    }

    private func receive(_ record: CKRecord) throws {
        guard let item = item(from: record) else { return }
        try store.apply(item)
        try store.setSystemFields(encodedSystemFields(of: record), for: item.key)
    }

    // MARK: - Record Mapping

    private func record(for item: SyncItem, id: CKRecord.ID, systemFields: Data?) -> CKRecord {
        let record = systemFields.flatMap(decodedRecord)
            ?? CKRecord(recordType: item.key.kind.rawValue, recordID: id)

        // Stored as a number so that no precision is lost.
        record["updatedAt"] = item.updatedAt.timeIntervalSinceReferenceDate
        record["isDeleted"] = item.isDeleted ? 1 : 0
        record["mergedInto"] = item.mergedInto?.uuidString
        record.encryptedValues["payload"] = item.payload
        return record
    }

    private func item(from record: CKRecord) -> SyncItem? {
        guard let key = SyncKey(recordName: record.recordID.recordName),
              let updatedAt = record["updatedAt"] as? Double else { return nil }

        return SyncItem(
            key: key,
            updatedAt: Date(timeIntervalSinceReferenceDate: updatedAt),
            isDeleted: record["isDeleted"] as? Int == 1,
            mergedInto: (record["mergedInto"] as? String).flatMap(UUID.init),
            payload: record.encryptedValues["payload"] as? Data
        )
    }

    private func encodedSystemFields(of record: CKRecord) -> Data {
        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: archiver)
        return archiver.encodedData
    }

    private func decodedRecord(_ data: Data) -> CKRecord? {
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        return CKRecord(coder: unarchiver)
    }
}
