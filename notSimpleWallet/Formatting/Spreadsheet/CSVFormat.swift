import Foundation

/// Reads and writes comma separated text.
enum CSVFormat {

    /// Characters that make a spreadsheet app treat a cell as a formula.
    private static let formulaStarts: Set<Character> = ["=", "+", "-", "@"]

    static func data(for sheet: SpreadsheetSheet, calendar: Calendar = .current) -> Data {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone

        func day(_ date: Date) -> String {
            let parts = gregorian.dateComponents([.year, .month, .day], from: date)
            return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        }

        func field(_ cell: SpreadsheetCell) -> String {
            let value: String
            switch cell {
            case .text(let text), .header(let text):
                // An apostrophe stops a note running as a formula.
                value = text.first.map(formulaStarts.contains) == true ? "'" + text : text
            case .money(let amount): value = "\(amount)"
            case .number(let number): value = "\(number)"
            case .date(let date): value = day(date)
            case .dateTime(let date):
                let time = gregorian.dateComponents([.hour, .minute], from: date)
                value = day(date) + String(format: " %02d:%02d", time.hour ?? 0, time.minute ?? 0)
            }
            guard value.contains(where: { ",;\t\"\n\r".contains($0) }) else { return value }
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }

        let lines = sheet.rows.map { $0.map(field).joined(separator: ",") }
        // The byte order mark makes Excel read the file as UTF-8.
        return Data(("\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    /// Splits text into rows of fields. Accepts commas, semicolons or tabs,
    /// as Excel's choice depends on the region.
    static func rows(from text: String) -> [[String]] {
        var text = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        if text.first == "\u{FEFF}" { text.removeFirst() }

        let headerLine = text.prefix { $0 != "\n" }
        let delimiter: Character = [",", ";", "\t"].max { first, second in
            headerLine.filter { $0 == first }.count < headerLine.filter { $0 == second }.count
        } ?? ","

        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var index = text.startIndex

        func endField() {
            // Remove the apostrophe added on export.
            if field.first == "'", field.dropFirst().first.map(formulaStarts.contains) == true {
                field.removeFirst()
            }
            row.append(field)
            field = ""
        }

        while index < text.endIndex {
            let character = text[index]
            let next = text.index(after: index)

            if quoted {
                if character != "\"" {
                    field.append(character)
                } else if next < text.endIndex, text[next] == "\"" {
                    field.append("\"")
                    index = next
                } else {
                    quoted = false
                }
            } else if character == "\"", field.isEmpty {
                quoted = true
            } else if character == delimiter {
                endField()
            } else if character == "\n" {
                endField()
                rows.append(row)
                row = []
            } else {
                field.append(character)
            }
            index = text.index(after: index)
        }

        if !field.isEmpty || !row.isEmpty {
            endField()
            rows.append(row)
        }
        return rows
    }
}
