import SwiftUI
import SwiftData

struct CategoryManagementView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    @State private var showCreateCategory = false
    @State private var categoryPendingDeletion: TransactionCategory?
    @State private var showDeleteConfirmation = false
    @State private var errorMessage = ""
    @State private var showError = false

    private var favouriteCategories: [TransactionCategory] {
        categories
            .filter(\.isFavourite)
            .sorted { $0.favouriteOrder < $1.favouriteOrder }
    }

    var body: some View {
        List {
            Section {
                ForEach(categories) { category in
                    categoryRow(category)
                }
            } header: {
                Text("Categories")
            } footer: {
                Text("Choose up to four favourites for quick access when adding a transaction. Deleting a category moves its existing transactions and recurring rules to Other.")
            }
        }
        .navigationTitle("Categories")
#if os(macOS)
        // Toolbar items of pushed screens are not shown inside a macOS sheet.
        .safeAreaInset(edge: .bottom) {
            Button {
                showCreateCategory = true
            } label: {
                Label("Create Category", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
#endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showCreateCategory = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Create Category")
            }
        }
        .sheet(isPresented: $showCreateCategory) {
            NavigationStack {
                CategoryEditorView()
            }
            .macSheetSize()
        }
        .confirmationDialog(
            "Delete Category?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Category", role: .destructive) {
                deletePendingCategory()
            }
            Button("Cancel", role: .cancel) {
                categoryPendingDeletion = nil
            }
        } message: {
            Text("All transactions and recurring rules using this category will be moved to Other. Their financial records will be kept.")
        }
        .alert("Category Action Failed", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .task {
            do {
                try dependencies.categoryManager.seedDefaultsAndMigrate()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func categoryRow(_ category: TransactionCategory) -> some View {
        HStack(spacing: 12) {
            CategoryIconView(category: category, size: 42)

            Text(category.name)
                .font(.body)

            Spacer()

            Button {
                toggleFavourite(category)
            } label: {
                Image(systemName: category.isFavourite ? "star.fill" : "star")
                    .foregroundStyle(category.isFavourite ? .yellow : .secondary)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(category.isFavourite ? "Remove favourite" : "Add favourite")

            if !category.isPermanent {
                Button(role: .destructive) {
                    categoryPendingDeletion = category
                    showDeleteConfirmation = true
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

    private func toggleFavourite(_ category: TransactionCategory) {
        do {
            try dependencies.categoryManager
                .setFavourite(!category.isFavourite, for: category)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func deletePendingCategory() {
        guard let category = categoryPendingDeletion else { return }
        do {
            try dependencies.categoryManager.delete(category)
            categoryPendingDeletion = nil
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

private struct CategoryEditorView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var symbolName = "tag.fill"
    @State private var colorHex = "2563EB"
    @State private var errorMessage = ""
    @State private var showError = false

    private let colors = [
        "2563EB", "0EA5E9", "0D9488", "16A34A",
        "65A30D", "CA8A04", "EA580C", "DC2626",
        "DB2777", "9333EA", "64748B", "475569"
    ]

    var body: some View {
        Form {
            Section("Details") {
                TextField("Category Name", text: $name)

                NavigationLink {
                    CategorySymbolPickerView(selection: $symbolName)
                } label: {
                    HStack {
                        Text("Icon")
                        Spacer()
                        Image(systemName: symbolName)
                            .font(.title2)
                            .foregroundStyle(Color(hex: colorHex))
                        Text("Choose")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Colour") {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible()), count: 6),
                    spacing: 14
                ) {
                    ForEach(colors, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 34, height: 34)
                                .overlay {
                                    if colorHex == hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                HStack(spacing: 12) {
                    CategoryPreviewIcon(symbolName: symbolName, colorHex: colorHex)
                    Text(name.isEmpty ? "New Category" : name)
                        .font(.headline)
                }
            } header: {
                Text("Preview")
            }
        }
        .navigationTitle("New Category")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { saveCategory() }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Unable to Create Category", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }

    private func saveCategory() {
        do {
            try dependencies.categoryManager.create(
                name: name,
                symbolName: symbolName,
                colorHex: colorHex
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

private struct CategoryPreviewIcon: View {
    let symbolName: String
    let colorHex: String

    var body: some View {
        Image(systemName: symbolName)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Color(hex: colorHex), in: Circle())
    }
}
