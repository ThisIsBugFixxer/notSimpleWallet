import SwiftUI

/// Four quick category buttons; empty slots show an "Add" button.
struct FavouriteCategoryShortcuts: View {

    let favourites: [TransactionCategory]
    let selectedCategoryID: UUID?
    let onSelect: (TransactionCategory) -> Void
    let onAdd: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                Spacer(minLength: 0)
                if index < favourites.count {
                    let category = favourites[index]
                    Button {
                        onSelect(category)
                    } label: {
                        VStack(spacing: 6) {
                            CategoryIconView(
                                category: category,
                                size: 48,
                                isSelected: selectedCategoryID == category.id
                            )
                            Text(category.name)
                                .font(.caption2)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        onAdd()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 48, height: 48)
                                .background(Color.secondary.opacity(0.10), in: Circle())
                            Text("Add")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 6)
    }
}
