import SwiftUI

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
