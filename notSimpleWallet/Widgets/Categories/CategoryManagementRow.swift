import SwiftUI

/// A category in the management list with favourite and delete buttons.
struct CategoryManagementRow: View {

    let category: TransactionCategory
    let onToggleFavourite: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CategoryIconView(category: category, size: 42)

            Text(category.name)
                .font(.body)

            Spacer()

            Button {
                onToggleFavourite()
            } label: {
                Image(systemName: category.isFavourite ? "star.fill" : "star")
                    .foregroundStyle(category.isFavourite ? .yellow : .secondary)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(category.isFavourite ? "Remove favourite" : "Add favourite")

            if !category.isPermanent {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(category.name)")
            }
        }
        .padding(.vertical, 4)
    }
}
