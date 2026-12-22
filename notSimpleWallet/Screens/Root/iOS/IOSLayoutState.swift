#if os(iOS)

import SwiftUI
import Observation

/// Presentation state for the iOS layouts (sidebar and Add Transaction panel).
/// Navigation state itself lives in `AppRouter`.
@MainActor
@Observable
final class IOSLayoutState {
    var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    var isCompactSidebarPresented = false
    var showAddTransactionPanel = false
}

#endif
