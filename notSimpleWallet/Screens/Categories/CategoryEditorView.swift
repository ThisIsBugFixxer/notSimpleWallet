import SwiftUI

struct CategoryEditorView: View {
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
        .inlineNavigationTitle()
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
