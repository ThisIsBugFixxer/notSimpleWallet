import SwiftUI

// All platform differences for view modifiers live in this one file.
// Each modifier does the macOS or iOS thing and is a no-op on the other
// platform, so screens never need their own #if blocks for these.

extension View {

    /// Gives a sheet a sensible minimum size on macOS, where sheets have no
    /// intrinsic size. Does nothing on iOS.
    func macSheetSize(minWidth: CGFloat = 480, minHeight: CGFloat = 420) -> some View {
#if os(macOS)
        frame(minWidth: minWidth, minHeight: minHeight)
#else
        self
#endif
    }
}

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

extension View {

    /// Shows the decimal keyboard on iOS. Does nothing on macOS.
    func decimalKeyboard() -> some View {
#if os(iOS)
        keyboardType(.decimalPad)
#else
        self
#endif
    }
}

extension View {

    /// Uses an inline navigation title on iOS. Does nothing on macOS.
    func inlineNavigationTitle() -> some View {
#if os(iOS)
        navigationBarTitleDisplayMode(.inline)
#else
        self
#endif
    }
}

extension View {

    /// Uses the inset grouped list style on iOS. Keeps the default on macOS.
    func insetGroupedListOnIOS() -> some View {
#if os(iOS)
        listStyle(.insetGrouped)
#else
        self
#endif
    }
}
