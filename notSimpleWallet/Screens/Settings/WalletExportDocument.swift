import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    nonisolated static var excelWorkbook: UTType {
        UTType(filenameExtension: "xlsx") ?? .data
    }
}

/// The finished file, handed to the system's save panel.
nonisolated struct WalletExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.excelWorkbook, .commaSeparatedText] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
