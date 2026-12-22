import SwiftUI

/// Form row showing the chosen category; tapping it opens the category picker.
struct CategorySelectionRow: View {

    let category: TransactionCategory?
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack {
                if let category {
                    CategoryIconView(category: category, size: 24)
                    Text(category.name)
                } else {
                    Image(systemName: "tag.fill")
                    Text("Choose Category")
                }
                Spacer()
                Text("Choose Category")
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
