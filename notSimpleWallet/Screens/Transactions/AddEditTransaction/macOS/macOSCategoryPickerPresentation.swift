#if os(macOS)

import SwiftUI

/// macOS: the category picker is always a sheet.
struct CategoryPickerPresentation: ViewModifier {

    @Binding var isPresented: Bool
    let categories: [TransactionCategory]
    @Binding var selectedCategoryID: UUID?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    CategoryPickerSheet(
                        categories: categories,
                        selectedCategoryID: $selectedCategoryID
                    )
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
    }
}

extension View {

    func categoryPickerPresentation(
        isPresented: Binding<Bool>,
        categories: [TransactionCategory],
        selectedCategoryID: Binding<UUID?>
    ) -> some View {
        modifier(
            CategoryPickerPresentation(
                isPresented: isPresented,
                categories: categories,
                selectedCategoryID: selectedCategoryID
            )
        )
    }
}

#endif
