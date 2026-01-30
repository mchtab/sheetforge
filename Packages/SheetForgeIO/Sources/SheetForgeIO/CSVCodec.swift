import Foundation
import SheetForgeCore

/// Handles reading and writing CSV and TSV files
public enum CSVCodec {
    /// Load a workbook from a CSV/TSV file
    public static func load(from url: URL, delimiter: String = ",") throws -> SheetForgeCore.Workbook {
        let content: String
        do {
            content = try String(contentsOf: url, encoding: .utf8)
        } catch {
            // Try other encodings
            if let data = FileManager.default.contents(atPath: url.path),
               let decoded = String(data: data, encoding: .isoLatin1) {
                content = decoded
            } else {
                throw IOError.readFailed("Could not decode file contents")
            }
        }

        let rows = parseCSV(content, delimiter: delimiter)
        let sheetName = url.deletingPathExtension().lastPathComponent

        let sheet = SheetForgeCore.Sheet(name: sheetName, cells: rows)
        return SheetForgeCore.Workbook(sheets: [sheet])
    }

    /// Save a workbook to a CSV/TSV file (values only, active sheet only)
    public static func save(_ workbook: SheetForgeCore.Workbook, to url: URL, delimiter: String = ",") throws {
        guard let sheet = workbook.activeSheet else {
            throw IOError.writeFailed("No active sheet")
        }

        var lines: [String] = []

        for row in sheet.cells {
            let escapedCells = row.map { cell -> String in
                // Get the display value (not formula)
                let value = cell.hasPrefix("=") ? "" : cell

                // Escape if needed
                if value.contains(delimiter) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
                    return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                }
                return value
            }
            lines.append(escapedCells.joined(separator: delimiter))
        }

        let content = lines.joined(separator: "\n")
        try content.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Detect the delimiter used in a CSV file
    public static func detectDelimiter(in content: String) -> String {
        let firstLine = content.components(separatedBy: .newlines).first ?? ""

        let commas = firstLine.filter { $0 == "," }.count
        let tabs = firstLine.filter { $0 == "\t" }.count
        let semicolons = firstLine.filter { $0 == ";" }.count

        if tabs > commas && tabs > semicolons {
            return "\t"
        } else if semicolons > commas {
            return ";"
        }
        return ","
    }

    // MARK: - Private Methods

    private static func parseCSV(_ content: String, delimiter: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false

        let delimChar = delimiter.first!
        let chars = Array(content)
        var i = 0

        while i < chars.count {
            let char = chars[i]

            if inQuotes {
                if char == "\"" {
                    // Check if this is an escaped quote
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        currentField.append("\"")
                        i += 2
                        continue
                    } else {
                        // End of quoted field
                        inQuotes = false
                        i += 1
                        continue
                    }
                } else {
                    currentField.append(char)
                    i += 1
                    continue
                }
            }

            if char == "\"" {
                inQuotes = true
                i += 1
            } else if char == delimChar {
                currentRow.append(currentField)
                currentField = ""
                i += 1
            } else if char == "\n" {
                currentRow.append(currentField)
                rows.append(currentRow)
                currentRow = []
                currentField = ""
                i += 1
            } else if char == "\r" {
                currentRow.append(currentField)
                rows.append(currentRow)
                currentRow = []
                currentField = ""
                i += 1
                // Skip \n if it follows \r
                if i < chars.count && chars[i] == "\n" {
                    i += 1
                }
            } else {
                currentField.append(char)
                i += 1
            }
        }

        // Handle last field/row
        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            rows.append(currentRow)
        }

        return rows
    }
}
