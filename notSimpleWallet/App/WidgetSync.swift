import SwiftUI
import SwiftData
import WidgetKit

/// Keeps the widget up to date. It watches the data itself, so every change
/// is covered without the managers knowing about the widget.
struct WidgetSync: ViewModifier {

    let wallets: [Wallet]

    @Query private var transactions: [WalletTransaction]

    @Environment(\.scenePhase) private var scenePhase

    private var snapshot: WidgetSnapshot? {
        WidgetSnapshotCalculator.snapshot(
            wallets: wallets,
            transactions: transactions
        )
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: snapshot, initial: true) { _, newSnapshot in
                publish(newSnapshot)
            }
            // A new period may have started while the app was away.
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    publish(snapshot)
                }
            }
    }

    private func publish(_ snapshot: WidgetSnapshot?) {
        WidgetSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshotStore.widgetKind)
    }
}
