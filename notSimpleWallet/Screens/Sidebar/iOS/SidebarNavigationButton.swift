#if os(iOS)

import SwiftUI

/// A section row in the iOS sidebars. Selecting it also closes the sidebar.
struct SidebarNavigationButton: View {

    let section: AppSection
    let layout: IOSLayoutState

    @Environment(AppRouter.self) private var router

    var body: some View {

        Button {

            router.selectedSection = section
            layout.columnVisibility = .detailOnly

            withAnimation {
                layout.isCompactSidebarPresented = false
            }

        } label: {

            Label(section.title, systemImage: section.systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(
            router.selectedSection == section
                ? Color.accentColor.opacity(0.15)
                : Color.clear
        )
    }
}

#endif
