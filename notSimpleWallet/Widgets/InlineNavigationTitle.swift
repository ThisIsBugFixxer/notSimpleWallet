import SwiftUI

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
