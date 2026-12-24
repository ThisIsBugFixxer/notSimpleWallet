import SwiftUI
import SwiftData
import WidgetKit

/// Keeps the widgets up to date. It watches the data itself, so every change
/// is covered without the managers knowing about the widget.
struct WidgetSync: ViewModifier {

    let wallets: [Wallet]

    @Query(sort: \WalletTransaction.date, order: .reverse)
    private var transactions: [WalletTransaction]

    @Query(sort: \TransactionCategory.name)
    private var categories: [TransactionCategory]

    @Environment(\.scenePhase) private var scenePhase

    private var snapshot: WidgetSnapshot? {
        WidgetSnapshotCalculator.snapshot(
            wallets: wallets,
            transactions: transactions,
            categories: categories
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
        WidgetCenter.shared.reloadAllTimelines()
    }
}
