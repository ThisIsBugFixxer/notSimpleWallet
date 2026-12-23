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
                    CategoryManagementRow(
                        category: category,
                        onToggleFavourite: { toggleFavourite(category) },
                        onDelete: {
                            categoryPendingDeletion = category
                            showDeleteConfirmation = true
                        }
                    )
                }
            } header: {
                Text("Categories")
            } footer: {
                Text("Choose up to four favourites for quick access when adding a transaction. Deleting a category moves its existing transactions and recurring rules to Other.")
            }
        }
        .navigationTitle("Categories")
        .macBottomAddButton("Create Category", systemImage: "plus") {
            showCreateCategory = true
        }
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
