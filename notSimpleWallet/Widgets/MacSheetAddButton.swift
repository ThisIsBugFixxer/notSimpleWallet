import SwiftUI

extension View {

    /// Adds a prominent button at the bottom of a screen on macOS.
    ///
    /// Toolbar items of pushed screens are not shown inside a macOS sheet, so
    /// screens in Settings use this to keep their "add" action visible.
    /// Does nothing on iOS, which keeps using the toolbar button.
    func macBottomAddButton(
        _ title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
#if os(macOS)
        safeAreaInset(edge: .bottom) {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
#else
        self
#endif
    }
}
