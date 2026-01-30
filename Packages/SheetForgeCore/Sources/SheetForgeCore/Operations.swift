import Foundation

/// Protocol for operations that can be applied to a workbook
public protocol WorkbookOp: Sendable {
    func apply(to workbook: Workbook) throws
    func undo(on workbook: Workbook) throws
}

/// Edit cells operation
public struct EditCellsOp: WorkbookOp {
    public let sheetIndex: Int
    public let range: RangeAddress
    public let newValues: [[String]]
    public let oldValues: [[String]]

    public init(sheetIndex: Int, range: RangeAddress, newValues: [[String]], oldValues: [[String]] = []) {
        self.sheetIndex = sheetIndex
        self.range = range
        self.newValues = newValues
        self.oldValues = oldValues
    }

    public static func capturing(sheetIndex: Int, range: RangeAddress, newValues: [[String]], from workbook: Workbook) -> EditCellsOp {
        guard sheetIndex < workbook.sheets.count else {
            return EditCellsOp(sheetIndex: sheetIndex, range: range, newValues: newValues, oldValues: [])
        }
        let sheet = workbook.sheets[sheetIndex]
        var captured: [[String]] = []
        for row in range.start.row...range.end.row {
            var rowValues: [String] = []
            for col in range.start.column...range.end.column {
                rowValues.append(sheet.cell(at: CellAddress(column: col, row: row)))
            }
            captured.append(rowValues)
        }
        return EditCellsOp(sheetIndex: sheetIndex, range: range, newValues: newValues, oldValues: captured)
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for row in range.start.row...range.end.row {
            let relRow = row - range.start.row
            guard relRow < newValues.count else { continue }
            for col in range.start.column...range.end.column {
                let relCol = col - range.start.column
                guard relCol < newValues[relRow].count else { continue }
                sheet.setCell(at: CellAddress(column: col, row: row), value: newValues[relRow][relCol])
            }
        }
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for row in range.start.row...range.end.row {
            let relRow = row - range.start.row
            guard relRow < oldValues.count else { continue }
            for col in range.start.column...range.end.column {
                let relCol = col - range.start.column
                guard relCol < oldValues[relRow].count else { continue }
                sheet.setCell(at: CellAddress(column: col, row: row), value: oldValues[relRow][relCol])
            }
        }
    }
}

/// Insert rows operation
public struct InsertRowsOp: WorkbookOp {
    public let sheetIndex: Int
    public let startRow: Int
    public let count: Int

    public init(sheetIndex: Int, startRow: Int, count: Int) {
        self.sheetIndex = sheetIndex
        self.startRow = startRow
        self.count = count
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]
        let colCount = sheet.columnCount

        for _ in 0..<count {
            let newRow = Array(repeating: "", count: max(colCount, 1))
            if startRow < sheet.cells.count {
                sheet.cells.insert(newRow, at: startRow)
            } else {
                sheet.cells.append(newRow)
            }
        }
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for _ in 0..<count {
            if startRow < sheet.cells.count {
                sheet.cells.remove(at: startRow)
            }
        }
    }
}

/// Delete rows operation
public struct DeleteRowsOp: WorkbookOp {
    public let sheetIndex: Int
    public let startRow: Int
    public let count: Int
    public let deletedRows: [[String]]

    public init(sheetIndex: Int, startRow: Int, count: Int, deletedRows: [[String]] = []) {
        self.sheetIndex = sheetIndex
        self.startRow = startRow
        self.count = count
        self.deletedRows = deletedRows
    }

    public static func capturing(sheetIndex: Int, startRow: Int, count: Int, from workbook: Workbook) -> DeleteRowsOp {
        guard sheetIndex < workbook.sheets.count else {
            return DeleteRowsOp(sheetIndex: sheetIndex, startRow: startRow, count: count, deletedRows: [])
        }
        let sheet = workbook.sheets[sheetIndex]
        var captured: [[String]] = []
        for row in startRow..<min(startRow + count, sheet.cells.count) {
            captured.append(sheet.cells[row])
        }
        return DeleteRowsOp(sheetIndex: sheetIndex, startRow: startRow, count: count, deletedRows: captured)
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for _ in 0..<count {
            if startRow < sheet.cells.count {
                sheet.cells.remove(at: startRow)
            }
        }
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for (i, row) in deletedRows.enumerated() {
            sheet.cells.insert(row, at: startRow + i)
        }
    }
}

/// Insert columns operation
public struct InsertColumnsOp: WorkbookOp {
    public let sheetIndex: Int
    public let startColumn: Int
    public let count: Int

    public init(sheetIndex: Int, startColumn: Int, count: Int) {
        self.sheetIndex = sheetIndex
        self.startColumn = startColumn
        self.count = count
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for i in 0..<sheet.cells.count {
            for _ in 0..<count {
                if startColumn < sheet.cells[i].count {
                    sheet.cells[i].insert("", at: startColumn)
                } else {
                    sheet.cells[i].append("")
                }
            }
        }

        for _ in 0..<count {
            if startColumn < sheet.columnMetas.count {
                sheet.columnMetas.insert(ColumnMeta(), at: startColumn)
            } else {
                sheet.columnMetas.append(ColumnMeta())
            }
        }
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for i in 0..<sheet.cells.count {
            for _ in 0..<count {
                if startColumn < sheet.cells[i].count {
                    sheet.cells[i].remove(at: startColumn)
                }
            }
        }

        for _ in 0..<count {
            if startColumn < sheet.columnMetas.count {
                sheet.columnMetas.remove(at: startColumn)
            }
        }
    }
}

/// Delete columns operation
public struct DeleteColumnsOp: WorkbookOp {
    public let sheetIndex: Int
    public let startColumn: Int
    public let count: Int
    public let deletedColumns: [[String]]
    public let deletedMetas: [ColumnMeta]

    public init(sheetIndex: Int, startColumn: Int, count: Int, deletedColumns: [[String]] = [], deletedMetas: [ColumnMeta] = []) {
        self.sheetIndex = sheetIndex
        self.startColumn = startColumn
        self.count = count
        self.deletedColumns = deletedColumns
        self.deletedMetas = deletedMetas
    }

    public static func capturing(sheetIndex: Int, startColumn: Int, count: Int, from workbook: Workbook) -> DeleteColumnsOp {
        guard sheetIndex < workbook.sheets.count else {
            return DeleteColumnsOp(sheetIndex: sheetIndex, startColumn: startColumn, count: count)
        }
        let sheet = workbook.sheets[sheetIndex]
        var capturedCols: [[String]] = []
        var capturedMetas: [ColumnMeta] = []

        for row in sheet.cells {
            var colValues: [String] = []
            for col in startColumn..<min(startColumn + count, row.count) {
                colValues.append(row[col])
            }
            capturedCols.append(colValues)
        }

        for col in startColumn..<min(startColumn + count, sheet.columnMetas.count) {
            capturedMetas.append(sheet.columnMetas[col])
        }

        return DeleteColumnsOp(sheetIndex: sheetIndex, startColumn: startColumn, count: count, deletedColumns: capturedCols, deletedMetas: capturedMetas)
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for i in 0..<sheet.cells.count {
            for _ in 0..<count {
                if startColumn < sheet.cells[i].count {
                    sheet.cells[i].remove(at: startColumn)
                }
            }
        }

        for _ in 0..<count {
            if startColumn < sheet.columnMetas.count {
                sheet.columnMetas.remove(at: startColumn)
            }
        }
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        for (i, colValues) in deletedColumns.enumerated() {
            if i < sheet.cells.count {
                for (j, value) in colValues.enumerated() {
                    sheet.cells[i].insert(value, at: startColumn + j)
                }
            }
        }

        for (j, meta) in deletedMetas.enumerated() {
            sheet.columnMetas.insert(meta, at: startColumn + j)
        }
    }
}

/// Rename sheet operation
public struct RenameSheetOp: WorkbookOp {
    public let sheetIndex: Int
    public let newName: String
    public let oldName: String

    public init(sheetIndex: Int, newName: String, oldName: String = "") {
        self.sheetIndex = sheetIndex
        self.newName = newName
        self.oldName = oldName
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        workbook.sheets[sheetIndex].name = newName
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        workbook.sheets[sheetIndex].name = oldName
    }
}

/// Add sheet operation
public struct AddSheetOp: WorkbookOp {
    public let name: String

    public init(name: String) {
        self.name = name
    }

    public func apply(to workbook: Workbook) throws {
        let sheet = Sheet(name: name)
        workbook.sheets.append(sheet)
        workbook.viewStates.append(SheetViewState())
    }

    public func undo(on workbook: Workbook) throws {
        guard !workbook.sheets.isEmpty else { return }
        workbook.sheets.removeLast()
        workbook.viewStates.removeLast()
    }
}

/// Duplicate sheet operation
public struct DuplicateSheetOp: WorkbookOp {
    public let sourceIndex: Int
    public let newName: String

    public init(sourceIndex: Int, newName: String) {
        self.sourceIndex = sourceIndex
        self.newName = newName
    }

    public func apply(to workbook: Workbook) throws {
        _ = workbook.duplicateSheet(at: sourceIndex, newName: newName)
    }

    public func undo(on workbook: Workbook) throws {
        let insertedIndex = sourceIndex + 1
        guard insertedIndex < workbook.sheets.count else { return }
        workbook.sheets.remove(at: insertedIndex)
        workbook.viewStates.remove(at: insertedIndex)
    }
}

/// Delete sheet operation
public struct DeleteSheetOp: WorkbookOp {
    public let sheetIndex: Int
    public let deletedSheet: Sheet?
    public let deletedViewState: SheetViewState?

    public init(sheetIndex: Int, deletedSheet: Sheet? = nil, deletedViewState: SheetViewState? = nil) {
        self.sheetIndex = sheetIndex
        self.deletedSheet = deletedSheet
        self.deletedViewState = deletedViewState
    }

    public static func capturing(sheetIndex: Int, from workbook: Workbook) -> DeleteSheetOp {
        guard sheetIndex < workbook.sheets.count else {
            return DeleteSheetOp(sheetIndex: sheetIndex)
        }
        return DeleteSheetOp(
            sheetIndex: sheetIndex,
            deletedSheet: workbook.sheets[sheetIndex],
            deletedViewState: workbook.viewStates[sheetIndex]
        )
    }

    public func apply(to workbook: Workbook) throws {
        _ = workbook.deleteSheet(at: sheetIndex)
    }

    public func undo(on workbook: Workbook) throws {
        guard let sheet = deletedSheet, let viewState = deletedViewState else { return }
        workbook.sheets.insert(sheet, at: sheetIndex)
        workbook.viewStates.insert(viewState, at: sheetIndex)
    }
}

/// Set header row operation
public struct SetHeaderRowOp: WorkbookOp {
    public let sheetIndex: Int
    public let hasHeader: Bool
    public let oldHasHeader: Bool

    public init(sheetIndex: Int, hasHeader: Bool, oldHasHeader: Bool = false) {
        self.sheetIndex = sheetIndex
        self.hasHeader = hasHeader
        self.oldHasHeader = oldHasHeader
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        workbook.sheets[sheetIndex].hasHeaderRow = hasHeader
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        workbook.sheets[sheetIndex].hasHeaderRow = oldHasHeader
    }
}

/// Sort operation (affects view state only)
public struct SortOp: WorkbookOp {
    public let sheetIndex: Int
    public let column: Int
    public let ascending: Bool
    public let oldSortColumn: Int?
    public let oldSortAscending: Bool
    public let oldVisibleIndices: [Int]?

    public init(sheetIndex: Int, column: Int, ascending: Bool, oldSortColumn: Int? = nil, oldSortAscending: Bool = true, oldVisibleIndices: [Int]? = nil) {
        self.sheetIndex = sheetIndex
        self.column = column
        self.ascending = ascending
        self.oldSortColumn = oldSortColumn
        self.oldSortAscending = oldSortAscending
        self.oldVisibleIndices = oldVisibleIndices
    }

    public static func capturing(sheetIndex: Int, column: Int, ascending: Bool, from workbook: Workbook) -> SortOp {
        guard sheetIndex < workbook.viewStates.count else {
            return SortOp(sheetIndex: sheetIndex, column: column, ascending: ascending)
        }
        let state = workbook.viewStates[sheetIndex]
        return SortOp(
            sheetIndex: sheetIndex,
            column: column,
            ascending: ascending,
            oldSortColumn: state.sortColumn,
            oldSortAscending: state.sortAscending,
            oldVisibleIndices: state.visibleRowIndices
        )
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count && sheetIndex < workbook.viewStates.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        var indices = Array(0..<sheet.rowCount)
        indices.sort { a, b in
            let valA = sheet.cell(at: CellAddress(column: column, row: a))
            let valB = sheet.cell(at: CellAddress(column: column, row: b))
            if ascending {
                return valA < valB
            } else {
                return valA > valB
            }
        }

        workbook.viewStates[sheetIndex].sortColumn = column
        workbook.viewStates[sheetIndex].sortAscending = ascending
        workbook.viewStates[sheetIndex].visibleRowIndices = indices
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.viewStates.count else { return }
        workbook.viewStates[sheetIndex].sortColumn = oldSortColumn
        workbook.viewStates[sheetIndex].sortAscending = oldSortAscending
        workbook.viewStates[sheetIndex].visibleRowIndices = oldVisibleIndices
    }
}

/// Filter operation (affects view state only)
public struct FilterOp: WorkbookOp {
    public let sheetIndex: Int
    public let column: Int
    public let filterText: String
    public let oldFilters: [Int: String]
    public let oldVisibleIndices: [Int]?

    public init(sheetIndex: Int, column: Int, filterText: String, oldFilters: [Int: String] = [:], oldVisibleIndices: [Int]? = nil) {
        self.sheetIndex = sheetIndex
        self.column = column
        self.filterText = filterText
        self.oldFilters = oldFilters
        self.oldVisibleIndices = oldVisibleIndices
    }

    public static func capturing(sheetIndex: Int, column: Int, filterText: String, from workbook: Workbook) -> FilterOp {
        guard sheetIndex < workbook.viewStates.count else {
            return FilterOp(sheetIndex: sheetIndex, column: column, filterText: filterText)
        }
        let state = workbook.viewStates[sheetIndex]
        return FilterOp(
            sheetIndex: sheetIndex,
            column: column,
            filterText: filterText,
            oldFilters: state.filters,
            oldVisibleIndices: state.visibleRowIndices
        )
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count && sheetIndex < workbook.viewStates.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        var newFilters = workbook.viewStates[sheetIndex].filters
        if filterText.isEmpty {
            newFilters.removeValue(forKey: column)
        } else {
            newFilters[column] = filterText
        }

        var indices = Array(0..<sheet.rowCount)
        for (col, text) in newFilters {
            indices = indices.filter { row in
                let cellValue = sheet.cell(at: CellAddress(column: col, row: row))
                return cellValue.localizedCaseInsensitiveContains(text)
            }
        }

        workbook.viewStates[sheetIndex].filters = newFilters
        workbook.viewStates[sheetIndex].visibleRowIndices = indices.isEmpty && newFilters.isEmpty ? nil : indices
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.viewStates.count else { return }
        workbook.viewStates[sheetIndex].filters = oldFilters
        workbook.viewStates[sheetIndex].visibleRowIndices = oldVisibleIndices
    }
}

/// Reorder columns operation - moves a column to a new position
public struct ReorderColumnsOp: WorkbookOp {
    public let sheetIndex: Int
    public let fromColumn: Int
    public let toColumn: Int

    public init(sheetIndex: Int, fromColumn: Int, toColumn: Int) {
        self.sheetIndex = sheetIndex
        self.fromColumn = fromColumn
        self.toColumn = toColumn
    }

    public static func capturing(sheetIndex: Int, fromColumn: Int, toColumn: Int, from workbook: Workbook) -> ReorderColumnsOp {
        // No extra state needed - we just need from/to for reversal
        return ReorderColumnsOp(sheetIndex: sheetIndex, fromColumn: fromColumn, toColumn: toColumn)
    }

    public func apply(to workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        moveColumn(in: sheet, from: fromColumn, to: toColumn)
    }

    public func undo(on workbook: Workbook) throws {
        guard sheetIndex < workbook.sheets.count else { return }
        let sheet = workbook.sheets[sheetIndex]

        // Reverse the operation: if we moved from A to B, undo moves from B back to A
        // The reversal depends on whether toColumn > fromColumn
        if toColumn > fromColumn {
            // Column was moved right, so now it's at toColumn-1 (since columns shifted left)
            // We need to move it back from toColumn-1 to fromColumn
            moveColumn(in: sheet, from: toColumn - 1, to: fromColumn)
        } else {
            // Column was moved left, so now it's at toColumn
            // We need to move it back from toColumn to fromColumn
            moveColumn(in: sheet, from: toColumn, to: fromColumn + 1)
        }
    }

    private func moveColumn(in sheet: Sheet, from: Int, to: Int) {
        guard from != to else { return }

        // Move column in each row
        for i in 0..<sheet.cells.count {
            guard from < sheet.cells[i].count else { continue }
            let value = sheet.cells[i].remove(at: from)
            let insertIndex = to > from ? to - 1 : to
            if insertIndex <= sheet.cells[i].count {
                sheet.cells[i].insert(value, at: insertIndex)
            } else {
                sheet.cells[i].append(value)
            }
        }

        // Move column metadata
        if from < sheet.columnMetas.count {
            let meta = sheet.columnMetas.remove(at: from)
            let insertIndex = to > from ? to - 1 : to
            if insertIndex <= sheet.columnMetas.count {
                sheet.columnMetas.insert(meta, at: insertIndex)
            } else {
                sheet.columnMetas.append(meta)
            }
        }
    }
}

/// Reorder sheets operation - moves a sheet to a new position
public struct ReorderSheetOp: WorkbookOp {
    public let fromIndex: Int
    public let toIndex: Int

    public init(fromIndex: Int, toIndex: Int) {
        self.fromIndex = fromIndex
        self.toIndex = toIndex
    }

    public func apply(to workbook: Workbook) throws {
        guard fromIndex != toIndex,
              fromIndex >= 0, fromIndex < workbook.sheets.count,
              toIndex >= 0, toIndex <= workbook.sheets.count else { return }

        let sheet = workbook.sheets.remove(at: fromIndex)
        let viewState = workbook.viewStates.remove(at: fromIndex)

        let insertIndex = toIndex > fromIndex ? toIndex - 1 : toIndex
        workbook.sheets.insert(sheet, at: insertIndex)
        workbook.viewStates.insert(viewState, at: insertIndex)
    }

    public func undo(on workbook: Workbook) throws {
        // Reverse the operation
        let currentIndex = toIndex > fromIndex ? toIndex - 1 : toIndex
        guard currentIndex >= 0, currentIndex < workbook.sheets.count else { return }

        let sheet = workbook.sheets.remove(at: currentIndex)
        let viewState = workbook.viewStates.remove(at: currentIndex)

        workbook.sheets.insert(sheet, at: fromIndex)
        workbook.viewStates.insert(viewState, at: fromIndex)
    }
}

/// Operation history for undo/redo
public final class OpHistory: @unchecked Sendable {
    private var undoStack: [any WorkbookOp] = []
    private var redoStack: [any WorkbookOp] = []

    public init() {}

    public func execute(_ op: any WorkbookOp, on workbook: Workbook) throws {
        try op.apply(to: workbook)
        undoStack.append(op)
        redoStack.removeAll()
    }

    public func undo(on workbook: Workbook) throws -> Bool {
        guard let op = undoStack.popLast() else { return false }
        try op.undo(on: workbook)
        redoStack.append(op)
        return true
    }

    public func redo(on workbook: Workbook) throws -> Bool {
        guard let op = redoStack.popLast() else { return false }
        try op.apply(to: workbook)
        undoStack.append(op)
        return true
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
