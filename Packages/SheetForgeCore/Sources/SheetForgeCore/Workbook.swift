import Foundation

/// Represents a cell address in A1 notation (e.g., "A1", "B10", "AA100")
public struct CellAddress: Hashable, Sendable, CustomStringConvertible {
    public let column: Int  // 0-indexed
    public let row: Int     // 0-indexed

    public init(column: Int, row: Int) {
        self.column = column
        self.row = row
    }

    /// Parse from A1 notation string
    public init?(_ a1: String) {
        let a1 = a1.uppercased()
        var colPart = ""
        var rowPart = ""

        for char in a1 {
            if char.isLetter {
                colPart.append(char)
            } else if char.isNumber {
                rowPart.append(char)
            }
        }

        guard !colPart.isEmpty, !rowPart.isEmpty, let rowNum = Int(rowPart), rowNum > 0 else {
            return nil
        }

        var col = 0
        for char in colPart {
            col = col * 26 + Int(char.asciiValue! - Character("A").asciiValue! + 1)
        }

        self.column = col - 1
        self.row = rowNum - 1
    }

    public var description: String {
        return columnLetter + String(row + 1)
    }

    public var columnLetter: String {
        var result = ""
        var col = column + 1
        while col > 0 {
            let rem = (col - 1) % 26
            result = String(UnicodeScalar(65 + rem)!) + result
            col = (col - 1) / 26
        }
        return result
    }
}

/// Represents a range of cells (e.g., "A1:B10", "Sheet2!A1:C5")
public struct RangeAddress: Hashable, Sendable, CustomStringConvertible {
    public let sheetName: String?
    public let start: CellAddress
    public let end: CellAddress

    public init(sheetName: String? = nil, start: CellAddress, end: CellAddress) {
        self.sheetName = sheetName
        self.start = start
        self.end = end
    }

    public init?(sheetName: String? = nil, start: CellAddress) {
        self.sheetName = sheetName
        self.start = start
        self.end = start
    }

    public var description: String {
        let rangeStr = start == end ? "\(start)" : "\(start):\(end)"
        if let sheet = sheetName {
            return "\(sheet)!\(rangeStr)"
        }
        return rangeStr
    }

    public var allAddresses: [CellAddress] {
        var addresses: [CellAddress] = []
        for row in start.row...end.row {
            for col in start.column...end.column {
                addresses.append(CellAddress(column: col, row: row))
            }
        }
        return addresses
    }
}

/// Represents the possible types of formula errors
public enum FormulaError: String, Error, Sendable, CustomStringConvertible {
    case divisionByZero = "#DIV/0!"
    case value = "#VALUE!"
    case reference = "#REF!"
    case name = "#NAME?"
    case notAvailable = "#N/A"
    case circular = "#CIRCULAR!"

    public var description: String { rawValue }

    public func explain() -> String {
        switch self {
        case .divisionByZero:
            return "Cannot divide by zero"
        case .value:
            return "The value used in the formula is of the wrong type"
        case .reference:
            return "The cell reference is not valid"
        case .name:
            return "The formula contains an unrecognized function or name"
        case .notAvailable:
            return "The requested value is not available"
        case .circular:
            return "The formula contains a circular reference"
        }
    }
}

/// Represents the computed value of a cell
public enum CellValue: Sendable, Equatable {
    case empty
    case text(String)
    case number(Double)
    case date(Date)
    case bool(Bool)
    case error(FormulaError)

    public var displayString: String {
        switch self {
        case .empty:
            return ""
        case .text(let s):
            return s
        case .number(let n):
            if n == n.rounded() && abs(n) < 1e15 {
                return String(format: "%.0f", n)
            }
            return String(n)
        case .date(let d):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return formatter.string(from: d)
        case .bool(let b):
            return b ? "TRUE" : "FALSE"
        case .error(let e):
            return e.rawValue
        }
    }
}

/// Type hint for columns
public enum TypeHint: String, Sendable {
    case text
    case number
    case date
    case boolean
    case auto
}

/// Metadata for a column
public struct ColumnMeta: Sendable {
    public var name: String?
    public var typeHint: TypeHint
    public var width: Double

    public static let defaultWidth: Double = 100

    public init(name: String? = nil, typeHint: TypeHint = .auto, width: Double = ColumnMeta.defaultWidth) {
        self.name = name
        self.typeHint = typeHint
        self.width = width
    }
}

/// Metadata for a row
public struct RowMeta: Sendable {
    public var height: Double

    public static let defaultHeight: Double = 24

    public init(height: Double = RowMeta.defaultHeight) {
        self.height = height
    }
}

/// A single sheet in a workbook
public final class Sheet: @unchecked Sendable {
    public var name: String
    public var cells: [[String]]  // raw strings (formula or value)
    public var columnMetas: [ColumnMeta]
    public var rowMetas: [RowMeta]
    public var hasHeaderRow: Bool
    public var hiddenColumns: Set<Int> = []
    public var hiddenRows: Set<Int> = []

    public init(name: String, cells: [[String]] = [], columnMetas: [ColumnMeta] = [], rowMetas: [RowMeta] = [], hasHeaderRow: Bool = false, hiddenColumns: Set<Int> = [], hiddenRows: Set<Int> = []) {
        self.name = name
        self.cells = cells
        self.columnMetas = columnMetas
        self.rowMetas = rowMetas
        self.hasHeaderRow = hasHeaderRow
        self.hiddenColumns = hiddenColumns
        self.hiddenRows = hiddenRows
    }

    // MARK: - Hide/Unhide

    public func hideColumn(_ index: Int) {
        hiddenColumns.insert(index)
    }

    public func unhideColumn(_ index: Int) {
        hiddenColumns.remove(index)
    }

    public func isColumnHidden(_ index: Int) -> Bool {
        hiddenColumns.contains(index)
    }

    public func hideRow(_ index: Int) {
        hiddenRows.insert(index)
    }

    public func unhideRow(_ index: Int) {
        hiddenRows.remove(index)
    }

    public func isRowHidden(_ index: Int) -> Bool {
        hiddenRows.contains(index)
    }

    /// Get adjacent hidden columns (for unhide menu)
    public func hiddenColumnsAdjacentTo(_ index: Int) -> [Int] {
        var result: [Int] = []
        if index > 0 && hiddenColumns.contains(index - 1) {
            result.append(index - 1)
        }
        if hiddenColumns.contains(index + 1) {
            result.append(index + 1)
        }
        return result
    }

    /// Get adjacent hidden rows (for unhide menu)
    public func hiddenRowsAdjacentTo(_ index: Int) -> [Int] {
        var result: [Int] = []
        if index > 0 && hiddenRows.contains(index - 1) {
            result.append(index - 1)
        }
        if hiddenRows.contains(index + 1) {
            result.append(index + 1)
        }
        return result
    }

    public var rowCount: Int { cells.count }
    public var columnCount: Int { cells.first?.count ?? 0 }

    /// Get column width (returns default if not set)
    public func columnWidth(at index: Int) -> Double {
        guard index >= 0 && index < columnMetas.count else {
            return ColumnMeta.defaultWidth
        }
        return columnMetas[index].width
    }

    /// Set column width
    public func setColumnWidth(at index: Int, width: Double) {
        ensureCapacity(row: 0, column: index)
        columnMetas[index].width = max(20, min(500, width))  // Clamp to reasonable range
    }

    /// Get row height (returns default if not set)
    public func rowHeight(at index: Int) -> Double {
        guard index >= 0 && index < rowMetas.count else {
            return RowMeta.defaultHeight
        }
        return rowMetas[index].height
    }

    /// Set row height
    public func setRowHeight(at index: Int, height: Double) {
        ensureRowMetas(row: index)
        rowMetas[index].height = max(12, min(200, height))  // Clamp to reasonable range
    }

    public func cell(at address: CellAddress) -> String {
        guard address.row < cells.count, address.column < cells[address.row].count else {
            return ""
        }
        return cells[address.row][address.column]
    }

    public func setCell(at address: CellAddress, value: String) {
        ensureCapacity(row: address.row, column: address.column)
        cells[address.row][address.column] = value
    }

    public func ensureCapacity(row: Int, column: Int) {
        while cells.count <= row {
            cells.append([])
        }
        for i in 0..<cells.count {
            while cells[i].count <= column {
                cells[i].append("")
            }
        }
        while columnMetas.count <= column {
            columnMetas.append(ColumnMeta())
        }
        ensureRowMetas(row: row)
    }

    private func ensureRowMetas(row: Int) {
        while rowMetas.count <= row {
            rowMetas.append(RowMeta())
        }
    }
}

/// View state for a sheet (sorting, filtering - does not mutate base data)
public struct SheetViewState: Sendable {
    public var visibleRowIndices: [Int]?  // nil means all visible
    public var sortColumn: Int?
    public var sortAscending: Bool = true
    public var filters: [Int: String] = [:]  // column index -> filter text

    public init() {}
}

/// A complete workbook with multiple sheets
public final class Workbook: @unchecked Sendable {
    public var sheets: [Sheet]
    public var activeSheetIndex: Int
    public var viewStates: [SheetViewState]

    public init(sheets: [Sheet] = [Sheet(name: "Sheet1")], activeSheetIndex: Int = 0) {
        self.sheets = sheets
        self.activeSheetIndex = activeSheetIndex
        self.viewStates = sheets.map { _ in SheetViewState() }
    }

    public var activeSheet: Sheet? {
        guard activeSheetIndex >= 0 && activeSheetIndex < sheets.count else { return nil }
        return sheets[activeSheetIndex]
    }

    public func sheet(named name: String) -> Sheet? {
        sheets.first { $0.name == name }
    }

    public func addSheet(name: String) -> Sheet {
        let sheet = Sheet(name: name)
        sheets.append(sheet)
        viewStates.append(SheetViewState())
        return sheet
    }

    public func duplicateSheet(at index: Int, newName: String) -> Sheet? {
        guard index >= 0 && index < sheets.count else { return nil }
        let original = sheets[index]
        let copy = Sheet(
            name: newName,
            cells: original.cells.map { $0 },
            columnMetas: original.columnMetas,
            rowMetas: original.rowMetas,
            hasHeaderRow: original.hasHeaderRow,
            hiddenColumns: original.hiddenColumns,
            hiddenRows: original.hiddenRows
        )
        sheets.insert(copy, at: index + 1)
        viewStates.insert(SheetViewState(), at: index + 1)
        return copy
    }

    public func deleteSheet(at index: Int) -> Bool {
        guard sheets.count > 1, index >= 0 && index < sheets.count else { return false }
        sheets.remove(at: index)
        viewStates.remove(at: index)
        if activeSheetIndex >= sheets.count {
            activeSheetIndex = sheets.count - 1
        }
        return true
    }

    public func renameSheet(at index: Int, to newName: String) -> Bool {
        guard index >= 0 && index < sheets.count else { return false }
        sheets[index].name = newName
        return true
    }
}
