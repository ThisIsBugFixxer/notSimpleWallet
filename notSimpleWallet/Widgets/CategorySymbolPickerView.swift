import SwiftUI
import SFSymbols

struct CategorySymbolPickerView: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var symbolCatalog: SFSymbols?
    @State private var loadError: String?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 10),
        count: 4
    )

    private var filteredSymbols: [SFSymbol] {
        guard let symbolCatalog else { return [] }
        guard !searchText.isEmpty else { return symbolCatalog.symbols }

        return symbolCatalog.symbols.filter { symbol in
            symbol.name.localizedCaseInsensitiveContains(searchText)
                || symbol.searchTerms.contains {
                    $0.localizedCaseInsensitiveContains(searchText)
                }
        }
    }

    var body: some View {
        Group {
            if let symbolCatalog {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredSymbols, id: \.name) { symbol in
                            Button {
                                selection = symbol.name
                                dismiss()
                            } label: {
                                VStack(spacing: 7) {
                                    Image(systemName: symbol.name)
                                        .font(.title2)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 52)
                                        .foregroundStyle(
                                            selection == symbol.name
                                                ? Color.accentColor
                                                : Color.primary
                                        )
                                        .background(
                                            selection == symbol.name
                                                ? Color.accentColor.opacity(0.12)
                                                : Color.secondary.opacity(0.08),
                                            in: RoundedRectangle(cornerRadius: 12)
                                        )
                                        .overlay {
                                            if selection == symbol.name {
                                                RoundedRectangle(cornerRadius: 12)
                                                    .stroke(Color.accentColor, lineWidth: 1.5)
                                            }
                                        }

                                    Text(symbol.name)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                .overlay {
                    if filteredSymbols.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    }
                }
            } else if let loadError {
                ContentUnavailableView(
                    "Unable to Load Symbols",
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
            } else {
                ProgressView("Loading SF Symbols…")
            }
        }
        .searchable(text: $searchText, prompt: "Search SF Symbols")
        .navigationTitle("Choose Icon")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .task {
            guard symbolCatalog == nil else { return }
            do {
                symbolCatalog = try await SFSymbols()
            } catch {
                loadError = error.localizedDescription
            }
        }
    }
}
