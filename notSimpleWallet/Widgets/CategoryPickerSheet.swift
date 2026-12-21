import SwiftUI

struct CategoryPickerSheet: View {
    let categories: [TransactionCategory]
    @Binding var selectedCategoryID: UUID?
    var onSelect: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 14),
        count: 3
    )

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(categories) { category in
                    Button {
                        selectedCategoryID = category.id
                        onSelect?()
                        dismiss()
                    } label: {
                        VStack(spacing: 8) {
                            CategoryIconView(
                                category: category,
                                size: 54,
                                isSelected: selectedCategoryID == category.id
                            )
                            Text(category.name)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .navigationTitle("Choose Category")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
