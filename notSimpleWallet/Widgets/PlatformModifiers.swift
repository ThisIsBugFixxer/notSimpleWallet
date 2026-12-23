import SwiftUI
#if os(macOS)
import AppKit
#endif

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

// MARK: - Layout

enum PlatformLayout {

    /// Whether a content column has room for a list and a detail pane side by
    /// side. macOS always uses two panes.
    static func usesTwoPanes(width: CGFloat) -> Bool {
#if os(macOS)
        true
#else
        width >= 680
#endif
    }
}

// MARK: - Surface Colours

extension Color {

    static var surfaceGrouped: Color {
#if os(iOS)
        Color(uiColor: .systemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
#else
        Color.gray.opacity(0.08)
#endif
    }

    static var surfaceSecondary: Color {
#if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .controlBackgroundColor)
#else
        Color.gray.opacity(0.04)
#endif
    }

    static var surfaceTertiary: Color {
#if os(iOS)
        Color(uiColor: .tertiarySystemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .underPageBackgroundColor)
#else
        Color.gray.opacity(0.12)
#endif
    }
}
