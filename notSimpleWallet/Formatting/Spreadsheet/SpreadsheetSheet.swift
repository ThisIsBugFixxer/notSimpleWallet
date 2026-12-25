import Foundation

/// One cell of an exported spreadsheet.
enum SpreadsheetCell: Equatable {
    case text(String)
    case header(String)
    case money(Decimal)
    case number(Int)
    case date(Date)
    case dateTime(Date)
}

/// One tab of a workbook. The first row is the header.
struct SpreadsheetSheet: Equatable {
    let name: String
    let columnWidths: [Int]
    let rows: [[SpreadsheetCell]]
}
