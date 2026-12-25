import Foundation

/// A sheet read from a file: rows of text, ready to validate.
struct SpreadsheetTable: Equatable {
    var rows: [[String]]
    /// Old Mac workbooks count days from 1904.
    var uses1904Dates = false
}

/// Reads the transactions sheet of an Excel workbook.
enum XLSXReader {

    enum Failure: Error {
        case unreadable
    }

    /// Reads the sheet with the given name, or the first sheet.
    static func table(from data: Data, preferredSheet: String) throws -> SpreadsheetTable {
        let files = try ZipArchive.read(data)

        let workbook = try parse(files["xl/workbook.xml"])
        let relationships = try parse(files["xl/_rels/workbook.xml.rels"])

        let sheets = workbook.filter { $0.name == "sheet" }
        guard let sheet = sheets.first(where: {
            $0.attributes["name"]?.caseInsensitiveCompare(preferredSheet) == .orderedSame
        }) ?? sheets.first,
              let relationshipID = sheet.attributes["r:id"],
              let target = relationships.first(where: {
                $0.attributes["Id"] == relationshipID
              })?.attributes["Target"] else {
            throw Failure.unreadable
        }

        let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/" + target

        // Excel keeps most text in one shared list.
        var shared: [String] = []
        if let strings = files["xl/sharedStrings.xml"] {
            for element in try parse(strings) {
                if element.name == "si" { shared.append("") }
                if element.name == "t", !element.isPhonetic, !shared.isEmpty {
                    shared[shared.count - 1] += element.text
                }
            }
        }

        var rows: [[String]] = []
        var type = ""
        var column = 0

        for element in try parse(files[path]) {
            switch element.name {
            case "row":
                // Keep row numbers matching the file, for error messages.
                let number = element.attributes["r"].flatMap(Int.init) ?? rows.count + 1
                guard number <= 100_000 else { throw Failure.unreadable }
                while rows.count < number { rows.append([]) }
                column = 0

            case "c":
                type = element.attributes["t"] ?? "n"
                if let reference = element.attributes["r"] {
                    column = columnIndex(reference)
                } else {
                    column = rows.last?.count ?? 0
                }
                guard column < 200, !rows.isEmpty else { throw Failure.unreadable }
                while rows[rows.count - 1].count <= column { rows[rows.count - 1].append("") }

            case "v", "t":
                guard !rows.isEmpty, column < rows[rows.count - 1].count,
                      !element.isPhonetic else { continue }
                if type == "s", element.name == "v" {
                    guard let index = Int(element.text), shared.indices.contains(index) else {
                        throw Failure.unreadable
                    }
                    rows[rows.count - 1][column] = shared[index]
                } else {
                    rows[rows.count - 1][column] += element.text
                }

            default:
                break
            }
        }

        let properties = workbook.first { $0.name == "workbookPr" }
        let date1904 = ["1", "true"].contains(properties?.attributes["date1904"] ?? "")
        return SpreadsheetTable(rows: rows, uses1904Dates: date1904)
    }

    private static func columnIndex(_ reference: String) -> Int {
        var index = 0
        for scalar in reference.unicodeScalars {
            guard (65...90).contains(scalar.value), index < 1000 else { break }
            index = index * 26 + Int(scalar.value) - 64
        }
        return max(index - 1, 0)
    }

    private static func parse(_ data: Data?) throws -> [XMLElementRecord] {
        guard let data else { throw Failure.unreadable }
        let collector = XMLCollector()
        let parser = XMLParser(data: data)
        parser.delegate = collector
        guard parser.parse() else { throw Failure.unreadable }
        return collector.elements
    }
}

nonisolated private struct XMLElementRecord {
    let name: String
    let attributes: [String: String]
    var text = ""
    /// Pronunciation hints, which aren't part of the value.
    var isPhonetic = false
}

/// Lists every element in document order, with the text directly inside it.
nonisolated private final class XMLCollector: NSObject, XMLParserDelegate {
    var elements: [XMLElementRecord] = []
    private var open: [Int] = []
    private var phoneticDepth = 0

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String]
    ) {
        // Some apps prefix every element, as in "x:row".
        let name = String(elementName.split(separator: ":").last ?? "")
        if name == "rPh" { phoneticDepth += 1 }
        open.append(elements.count)
        elements.append(XMLElementRecord(
            name: name, attributes: attributes, isPhonetic: phoneticDepth > 0
        ))
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if let index = open.last { elements[index].text += string }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?
    ) {
        if elementName.split(separator: ":").last == "rPh" { phoneticDepth -= 1 }
        _ = open.popLast()
    }
}
