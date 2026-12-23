#if os(iOS)

import SwiftUI

/// Settings that only exist on iOS.
struct PlatformSettingsSections: View {

    @AppStorage("addTransactionPanelPosition") private var addTransactionPanelPosition = "right"

    var body: some View {
        Section("Add Transaction Panel") {
            Picker("Position", selection: $addTransactionPanelPosition) {
                Text("Left").tag("left")
                Text("Middle").tag("centre")
                Text("Right").tag("right")

            }
            .pickerStyle(.segmented)
        }
    }
}

#endif
