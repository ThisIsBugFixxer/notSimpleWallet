import SwiftUI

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
