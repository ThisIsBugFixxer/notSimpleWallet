import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// The Export and Import buttons for the selected wallet.
struct WalletDataSection: View {

    let wallet: WalletSnapshot

    @Query private var transactions: [WalletTransaction]
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    @State private var chooseFormat = false
    @State private var document: WalletExportDocument?
    @State private var exportType = UTType.commaSeparatedText
    @State private var showExporter = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Button {
                chooseFormat = true
            } label: {
                Label("Export Wallet", systemImage: "square.and.arrow.up")
            }
            .confirmationDialog("Export \(wallet.name)", isPresented: $chooseFormat, titleVisibility: .visible) {
                Button("Excel, with Totals") { export(as: .excelWorkbook) }
                Button("CSV, Transactions Only") { export(as: .commaSeparatedText) }
                Button("Cancel", role: .cancel) { }
            }

            NavigationLink {
                WalletImportView(wallet: wallet)
            } label: {
                Label("Import to Wallet", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("\(wallet.name) Data")
        }
        .fileExporter(
            isPresented: $showExporter,
            document: document,
            contentType: exportType,
            defaultFilename: "\(wallet.name) transactions"
                .replacingOccurrences(of: "/", with: "-")
        ) { result in
            if case .failure(let error) = result {
                errorMessage = error.localizedDescription
            }
        }
        .alert(
            "Unable to Export",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func export(as type: UTType) {
        let sheets = WalletExportCalculator.sheets(
            wallet: wallet,
            transactions: transactions.map(TransactionSnapshot.init),
            categories: categories
        )
        // CSV holds one table: the raw data.
        let data = type == .excelWorkbook
            ? XLSXWriter.data(for: sheets)
            : CSVFormat.data(for: sheets[0])

        document = WalletExportDocument(data: data)
        exportType = type
        showExporter = true
    }
}
