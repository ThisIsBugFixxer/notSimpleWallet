import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Explains the file format, checks the chosen file, then asks before adding.
struct WalletImportView: View {

    let wallet: WalletSnapshot

    @Environment(AppDependencies.self) private var dependencies
    @Query private var transactions: [WalletTransaction]
    @Query(sort: \TransactionCategory.name) private var categories: [TransactionCategory]

    @State private var showImporter = false
    @State private var plan: WalletImportCalculator.Plan?
    @State private var problems: [String] = []
    @State private var importedCount: Int?

    var body: some View {
        List {
            Section {
                Button {
                    showImporter = true
                } label: {
                    Label("Choose File", systemImage: "doc.badge.plus")
                }
            } footer: {
                Text("Adds transactions to \(wallet.name). You can check the result before anything is saved.")
            }

            if let importedCount {
                Section {
                    Label("Added \(importedCount) transactions.", systemImage: "checkmark.circle.fill")
                }
            }

            if !problems.isEmpty {
                Section("Nothing Was Imported") {
                    ForEach(problems, id: \.self) { problem in
                        Label(problem, systemImage: "exclamationmark.triangle")
                    }
                }
            }

            if let plan {
                preview(plan)
            }

            instructions
        }
        .navigationTitle("Import to Wallet")
        .inlineNavigationTitle()
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.excelWorkbook, .commaSeparatedText]
        ) { result in
            check(result)
        }
    }

    // MARK: - Preview

    private func preview(_ plan: WalletImportCalculator.Plan) -> some View {
        Section("Ready to Import") {
            LabeledContent("To add", value: "\(plan.additions.count)")
            if plan.alreadyPresent > 0 {
                LabeledContent("Already in wallet, skipped", value: "\(plan.alreadyPresent)")
            }
            if plan.possibleDuplicates > 0 {
                LabeledContent("Look like existing ones", value: "\(plan.possibleDuplicates)")
            }
            if !plan.newCategoryNames.isEmpty {
                LabeledContent("New categories", value: plan.newCategoryNames.joined(separator: ", "))
            }

            Button("Import \(plan.additions.count) Transactions") {
                importPlan(plan)
            }
            .disabled(plan.additions.isEmpty)
        }
    }

    // MARK: - Instructions

    private var instructions: some View {
        Group {
            Section("File Format") {
                Text("Use an Excel (.xlsx) or CSV file. In Excel, the sheet named Transactions is read, or the first sheet. The first row must hold the column names.")
                Text("The easiest way is to export a wallet and edit that file.")
            }

            Section("Required Columns") {
                LabeledContent("Date", value: "2026-12-25")
                LabeledContent("Type", value: "Expense or Income")
                LabeledContent("Category", value: "Food")
                LabeledContent("Amount", value: "12.50")
            }

            Section("Optional Columns") {
                LabeledContent("Note", value: "Any text")
                LabeledContent("Currency", value: "Must be \(wallet.currencyCode.rawValue)")
                LabeledContent("Date Added", value: "2026-12-25")
                LabeledContent("ID", value: "From an export")
            }

            Section("Good to Know") {
                Text("Amounts are positive, use a full stop for decimals, and have no currency symbol or thousands separator.")
                Text("Rows with an ID already in this wallet are skipped, not updated. Leave ID empty for new transactions.")
                Text("Unknown categories are created. Recurring rules aren't imported.")
                Text("If any row has a problem, nothing is imported.")
            }
        }
    }

    // MARK: - Actions

    private func check(_ result: Result<URL, Error>) {
        plan = nil
        problems = []
        importedCount = nil

        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }

            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 10_000_000 else {
                problems = ["The file is larger than 10 MB."]
                return
            }

            plan = try makePlan(from: Data(contentsOf: url), isExcel: url.pathExtension.lowercased() == "xlsx")
        } catch let invalid as WalletImportCalculator.Invalid {
            problems = invalid.problems
        } catch {
            problems = ["The file couldn't be read. Save it as .xlsx or UTF-8 CSV and try again."]
        }
    }

    private func makePlan(from data: Data, isExcel: Bool) throws -> WalletImportCalculator.Plan {
        let table: SpreadsheetTable
        if isExcel {
            table = try XLSXReader.table(
                from: data,
                preferredSheet: WalletExportCalculator.transactionsSheetName
            )
        } else {
            guard let text = String(data: data, encoding: .utf8) else {
                throw CocoaError(.fileReadInapplicableStringEncoding)
            }
            table = SpreadsheetTable(rows: CSVFormat.rows(from: text))
        }

        let rows = try WalletImportCalculator.rows(
            from: table,
            currencyCode: wallet.currencyCode.rawValue
        )
        return WalletImportCalculator.plan(
            rows: rows,
            walletID: wallet.id,
            existing: transactions.map(TransactionSnapshot.init),
            categoryNames: categories.map(\.name)
        )
    }

    private func importPlan(_ plan: WalletImportCalculator.Plan) {
        do {
            try dependencies.transactionManager.importTransactions(plan, into: wallet.id)
            importedCount = plan.additions.count
        } catch {
            problems = [error.localizedDescription]
        }
        self.plan = nil
    }
}
