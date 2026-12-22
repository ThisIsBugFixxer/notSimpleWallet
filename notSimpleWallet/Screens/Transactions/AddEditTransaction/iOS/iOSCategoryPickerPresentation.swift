#if os(iOS)

import SwiftUI

/// iOS: a sheet on compact widths, a floating panel on regular widths.
struct CategoryPickerPresentation: ViewModifier {

    @Binding var isPresented: Bool
    let categories: [TransactionCategory]
    @Binding var selectedCategoryID: UUID?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @AppStorage("categoryPickerPosition") private var categoryPickerPosition = "right"

    private var panelAlignment: Alignment {
        switch categoryPickerPosition {
        case "left": .leading
        case "centre": .center
        default: .trailing
        }
    }

    private var sheetBinding: Binding<Bool> {
        Binding(
            get: { isPresented && horizontalSizeClass != .regular },
            set: { isPresented = $0 }
        )
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: sheetBinding) {
                NavigationStack {
                    CategoryPickerSheet(
                        categories: categories,
                        selectedCategoryID: $selectedCategoryID
                    )
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .overlay {
                if isPresented && horizontalSizeClass == .regular {
                    GeometryReader { geometry in
                        ZStack {
                            Color.black.opacity(0.12)
                                .ignoresSafeArea()
                                .onTapGesture { isPresented = false }

                            NavigationStack {
                                CategoryPickerSheet(
                                    categories: categories,
                                    selectedCategoryID: $selectedCategoryID,
                                    onSelect: { isPresented = false }
                                )
                            }
                            .frame(
                                width: min(360, max(280, geometry.size.width - 32)),
                                height: min(520, max(320, geometry.size.height - 32))
                            )
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .shadow(radius: 12)
                            .frame(
                                maxWidth: .infinity,
                                maxHeight: .infinity,
                                alignment: panelAlignment
                            )
                            .padding(12)
                        }
                    }
                    .transition(.opacity)
                    .zIndex(10)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isPresented)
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
