import SwiftUI

/// The root layout for the current platform. The only thing that differs
/// between platforms here is which layout type is used, so one file is enough.
#if os(macOS)
typealias PlatformRootLayout = MacRootLayout
#else
typealias PlatformRootLayout = IOSRootLayout
#endif
