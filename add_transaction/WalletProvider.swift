import SwiftUI
import WidgetKit

struct WalletEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct WalletProvider: TimelineProvider {

    func placeholder(in context: Context) -> WalletEntry {
        WalletEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (WalletEntry) -> Void) {
        let stored = WidgetSnapshotStore.load()
        let snapshot = context.isPreview ? stored ?? .sample : stored
        completion(WalletEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WalletEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load()
        var entries = [WalletEntry(date: now, snapshot: snapshot)]

        // Redraw when the period ends, so old figures are not shown as current.
        if let snapshot, snapshot.periodEndExclusive > now {
            entries.append(WalletEntry(date: snapshot.periodEndExclusive, snapshot: snapshot))
        }

        // The app reloads the timeline whenever the figures change.
        completion(Timeline(entries: entries, policy: .never))
    }
}

