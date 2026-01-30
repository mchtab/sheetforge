import Foundation
import CoreXLSX
import SheetForgeCore

/// Handles reading and writing XLSX files
public enum XLSXCodec {
    /// Load a workbook from an XLSX file
    public static func load(from url: URL) throws -> SheetForgeCore.Workbook {
        guard let file = XLSXFile(filepath: url.path) else {
            throw IOError.readFailed("Could not open XLSX file")
        }

        let workbook = SheetForgeCore.Workbook(sheets: [])

        // Get shared strings for text lookup
        let sharedStrings = try? file.parseSharedStrings()

        // Get styles for date detection
        let styles = try? file.parseStyles()
        let dateFormatIds = getDateFormatIds(from: styles)

        // Parse workbook structure - parseWorkbooks returns [CoreXLSX.Workbook]
        guard let workbooks = try? file.parseWorkbooks(), let wb = workbooks.first else {
            throw IOError.invalidFile("Could not parse workbook structure")
        }

        // Get sheet names from workbook
        let sheetItems = wb.sheets.items

        // Get worksheet paths
        let worksheetPaths = try file.parseWorksheetPaths()

        for (idx, sheetInfo) in sheetItems.enumerated() {
            let sheetName = sheetInfo.name ?? "Sheet\(idx + 1)"

            guard idx < worksheetPaths.count else { continue }

            let worksheetPath = worksheetPaths[idx]
            guard let worksheet = try? file.parseWorksheet(at: worksheetPath) else { continue }

            let sheet = SheetForgeCore.Sheet(name: sheetName)

            // Parse cells
            if let sheetData = worksheet.data {
                for row in sheetData.rows {
                    let rowIndex = Int(row.reference) - 1
                    sheet.ensureCapacity(row: rowIndex, column: 0)

                    for cell in row.cells {
                        guard let colIndex = columnIndex(from: cell.reference) else { continue }
                        sheet.ensureCapacity(row: rowIndex, column: colIndex)

                        let rawValue = getCellRawValue(
                            cell: cell,
                            sharedStrings: sharedStrings,
                            styles: styles,
                            dateFormatIds: dateFormatIds
                        )
                        sheet.cells[rowIndex][colIndex] = rawValue
                    }
                }
            }

            workbook.sheets.append(sheet)
            workbook.viewStates.append(SheetViewState())
        }

        // Ensure at least one sheet
        if workbook.sheets.isEmpty {
            workbook.sheets.append(SheetForgeCore.Sheet(name: "Sheet1"))
            workbook.viewStates.append(SheetViewState())
        }

        return workbook
    }

    /// Save a workbook to an XLSX file
    public static func save(_ workbook: SheetForgeCore.Workbook, to url: URL) throws {
        let writer = XLSXWriter(workbook: workbook)
        try writer.write(to: url)
    }

    // MARK: - Private Helpers

    private static func columnIndex(from reference: CellReference) -> Int? {
        let refString = reference.description
        var colPart = ""
        for char in refString {
            if char.isLetter {
                colPart.append(char)
            } else {
                break
            }
        }

        guard !colPart.isEmpty else { return nil }

        var col = 0
        for char in colPart.uppercased() {
            col = col * 26 + Int(char.asciiValue! - Character("A").asciiValue! + 1)
        }
        return col - 1
    }

    private static func getDateFormatIds(from styles: Styles?) -> Set<UInt> {
        var dateFormatIds = Set<UInt>()

        // Built-in Excel date format IDs
        let builtInDateFormats: Set<UInt> = [14, 15, 16, 17, 18, 19, 20, 21, 22, 45, 46, 47]
        dateFormatIds.formUnion(builtInDateFormats)

        // Custom date formats
        if let numFmts = styles?.numberFormats?.items {
            for fmt in numFmts {
                let code = fmt.formatCode.lowercased()
                if code.contains("yy") || code.contains("mm") || code.contains("dd") ||
                   code.contains("h:") || code.contains(":s") {
                    dateFormatIds.insert(UInt(fmt.id))
                }
            }
        }

        return dateFormatIds
    }

    private static func getCellRawValue(
        cell: Cell,
        sharedStrings: SharedStrings?,
        styles: Styles?,
        dateFormatIds: Set<UInt>
    ) -> String {
        // Check for formula
        if let formula = cell.formula {
            return "=\(formula.value ?? "")"
        }

        // Get the raw value
        guard let value = cell.value else { return "" }

        // Handle shared strings
        if cell.type == .sharedString, let idx = Int(value), let ss = sharedStrings {
            if idx < ss.items.count {
                return ss.items[idx].text ?? ""
            }
            return ""
        }

        // Handle dates
        if let styleIndex = cell.styleIndex,
           let cellFormats = styles?.cellFormats?.items,
           Int(styleIndex) < cellFormats.count {
            let cellFormat = cellFormats[Int(styleIndex)]
            let numFmtId = UInt(cellFormat.numberFormatId)
            if dateFormatIds.contains(numFmtId) {
                // Convert Excel serial date to Date
                if let serial = Double(value) {
                    let date = excelSerialToDate(serial)
                    let formatter = DateFormatter()
                    formatter.dateStyle = .medium
                    return formatter.string(from: date)
                }
            }
        }

        // Return raw value for numbers and other types
        return value
    }

    private static func excelSerialToDate(_ serial: Double) -> Date {
        // Excel's epoch is January 1, 1900 (with the 1900 leap year bug)
        // Serial number 1 = January 1, 1900
        // We need to subtract 1 because day 1 is Jan 1, 1900
        // Also account for the Excel leap year bug (day 60 = Feb 29, 1900 which didn't exist)
        var adjustedSerial = serial
        if serial >= 60 {
            adjustedSerial -= 1
        }
        adjustedSerial -= 1

        let secondsPerDay: Double = 86400
        let excelEpoch = DateComponents(calendar: .current, year: 1900, month: 1, day: 1).date!
        return excelEpoch.addingTimeInterval(adjustedSerial * secondsPerDay)
    }
}
