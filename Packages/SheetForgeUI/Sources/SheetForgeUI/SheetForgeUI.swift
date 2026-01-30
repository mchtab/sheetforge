// SheetForgeUI - User interface components for SheetForge
// This module provides AppKit grid and SwiftUI panels for the spreadsheet editor.

import AppKit
import SwiftUI
import SheetForgeCore

/// The main spreadsheet document controller
@MainActor
public class SpreadsheetDocument: NSObject, ObservableObject {
    @Published public var workbook: Workbook
    @Published public var activeSheetIndex: Int = 0
    @Published public var selection: CellSelection = CellSelection()
    @Published public var isEditing: Bool = false

    // Search match highlighting
    @Published public var searchMatches: [CellAddress] = []
    @Published public var currentSearchMatchIndex: Int = -1

    public let opHistory = OpHistory()
    public let calcEngine = CalcEngine()

    public var fileURL: URL?

    public init(workbook: Workbook = Workbook()) {
        self.workbook = workbook
        super.init()
        recalculate()
    }

    /// Recalculate all formulas in the workbook
    public func recalculate() {
        calcEngine.recalculate(workbook)
    }

    /// Get the display value for a cell (calculated result for formulas)
    public func getDisplayValue(at address: CellAddress) -> String {
        let key = CellKey(sheetIndex: activeSheetIndex, address: address)
        return calcEngine.getDisplayValue(key, workbook: workbook)
    }

    /// Get the computed value for a cell
    public func getComputedValue(at address: CellAddress) -> CellValue {
        let key = CellKey(sheetIndex: activeSheetIndex, address: address)
        return calcEngine.getValue(key, workbook: workbook)
    }

    public var activeSheet: Sheet? {
        guard activeSheetIndex >= 0 && activeSheetIndex < workbook.sheets.count else { return nil }
        return workbook.sheets[activeSheetIndex]
    }

    // MARK: - Sheet Operations

    public func addSheet(name: String? = nil) {
        let baseName = name ?? "Sheet"
        var newName = baseName
        var counter = workbook.sheets.count + 1

        while workbook.sheets.contains(where: { $0.name == newName }) {
            newName = "\(baseName)\(counter)"
            counter += 1
        }

        let op = AddSheetOp(name: newName)
        try? opHistory.execute(op, on: workbook)
        activeSheetIndex = workbook.sheets.count - 1
    }

    public func duplicateSheet(at index: Int) {
        guard index >= 0 && index < workbook.sheets.count else { return }
        let originalName = workbook.sheets[index].name
        var newName = "\(originalName) Copy"
        var counter = 2

        while workbook.sheets.contains(where: { $0.name == newName }) {
            newName = "\(originalName) Copy \(counter)"
            counter += 1
        }

        let op = DuplicateSheetOp(sourceIndex: index, newName: newName)
        try? opHistory.execute(op, on: workbook)
        activeSheetIndex = index + 1
    }

    public func renameSheet(at index: Int, to newName: String) {
        guard index >= 0 && index < workbook.sheets.count else { return }
        let oldName = workbook.sheets[index].name
        let op = RenameSheetOp(sheetIndex: index, newName: newName, oldName: oldName)
        try? opHistory.execute(op, on: workbook)
    }

    public func deleteSheet(at index: Int) {
        guard workbook.sheets.count > 1, index >= 0 && index < workbook.sheets.count else { return }
        let op = DeleteSheetOp.capturing(sheetIndex: index, from: workbook)
        try? opHistory.execute(op, on: workbook)

        if activeSheetIndex >= workbook.sheets.count {
            activeSheetIndex = workbook.sheets.count - 1
        }
    }

    public func reorderSheet(from sourceIndex: Int, to destinationIndex: Int) {
        guard sourceIndex != destinationIndex,
              sourceIndex >= 0, sourceIndex < workbook.sheets.count,
              destinationIndex >= 0, destinationIndex <= workbook.sheets.count else { return }

        let op = ReorderSheetOp(fromIndex: sourceIndex, toIndex: destinationIndex)
        try? opHistory.execute(op, on: workbook)

        // Update active sheet index to follow the moved sheet
        if activeSheetIndex == sourceIndex {
            activeSheetIndex = destinationIndex > sourceIndex ? destinationIndex - 1 : destinationIndex
        } else if sourceIndex < activeSheetIndex && destinationIndex > activeSheetIndex {
            activeSheetIndex -= 1
        } else if sourceIndex > activeSheetIndex && destinationIndex <= activeSheetIndex {
            activeSheetIndex += 1
        }
    }

    // MARK: - Cell Operations

    public func setCell(at address: CellAddress, value: String) {
        guard let _ = activeSheet else { return }
        let range = RangeAddress(start: address, end: address)
        let op = EditCellsOp.capturing(sheetIndex: activeSheetIndex, range: range, newValues: [[value]], from: workbook)
        try? opHistory.execute(op, on: workbook)

        // Recalculate affected cells
        let changedKey = CellKey(sheetIndex: activeSheetIndex, address: address)
        calcEngine.recalculateAffected(by: [changedKey], workbook: workbook)
    }

    public func setCells(in range: RangeAddress, values: [[String]]) {
        let op = EditCellsOp.capturing(sheetIndex: activeSheetIndex, range: range, newValues: values, from: workbook)
        try? opHistory.execute(op, on: workbook)

        // Recalculate affected cells
        var changedKeys = Set<CellKey>()
        for addr in range.allAddresses {
            changedKeys.insert(CellKey(sheetIndex: activeSheetIndex, address: addr))
        }
        calcEngine.recalculateAffected(by: changedKeys, workbook: workbook)
    }

    // MARK: - Undo/Redo

    public func undo() {
        _ = try? opHistory.undo(on: workbook)
        recalculate()
        objectWillChange.send()
    }

    public func redo() {
        _ = try? opHistory.redo(on: workbook)
        recalculate()
        objectWillChange.send()
    }

    public var canUndo: Bool { opHistory.canUndo }
    public var canRedo: Bool { opHistory.canRedo }
}

/// Selection mode for whole column/row/sheet selection
public enum SelectionMode: Sendable {
    case cells           // Normal cell range selection
    case columns         // Entire column(s) selected
    case rows            // Entire row(s) selected
    case entireSheet     // Entire sheet selected
}

/// Represents the current cell selection
public struct CellSelection {
    public var anchor: CellAddress?
    public var extent: CellAddress?
    public var mode: SelectionMode

    // For column/row selection, store the indices
    public var selectedColumns: ClosedRange<Int>?
    public var selectedRows: ClosedRange<Int>?

    public init(anchor: CellAddress? = nil, extent: CellAddress? = nil, mode: SelectionMode = .cells) {
        self.anchor = anchor
        self.extent = extent
        self.mode = mode
    }

    // Create column selection
    public static func columns(_ range: ClosedRange<Int>) -> CellSelection {
        var sel = CellSelection(mode: .columns)
        sel.selectedColumns = range
        return sel
    }

    // Create row selection
    public static func rows(_ range: ClosedRange<Int>) -> CellSelection {
        var sel = CellSelection(mode: .rows)
        sel.selectedRows = range
        return sel
    }

    // Create entire sheet selection
    public static func entireSheet() -> CellSelection {
        return CellSelection(mode: .entireSheet)
    }

    public var range: RangeAddress? {
        guard let anchor = anchor else { return nil }
        let end = extent ?? anchor
        return RangeAddress(
            start: CellAddress(
                column: min(anchor.column, end.column),
                row: min(anchor.row, end.row)
            ),
            end: CellAddress(
                column: max(anchor.column, end.column),
                row: max(anchor.row, end.row)
            )
        )
    }

    public var isSingleCell: Bool {
        guard mode == .cells else { return false }
        guard let anchor = anchor else { return false }
        guard let extent = extent else { return true }
        return anchor == extent
    }

    // Check if a cell is within the selection
    public func contains(column: Int, row: Int, totalRows: Int, totalCols: Int) -> Bool {
        switch mode {
        case .entireSheet:
            return true
        case .columns:
            if let cols = selectedColumns {
                return cols.contains(column)
            }
            return false
        case .rows:
            if let rows = selectedRows {
                return rows.contains(row)
            }
            return false
        case .cells:
            guard let range = range else { return false }
            return column >= range.start.column && column <= range.end.column &&
                   row >= range.start.row && row <= range.end.row
        }
    }

    // Check if entire column is selected
    public func isColumnSelected(_ col: Int) -> Bool {
        switch mode {
        case .entireSheet:
            return true
        case .columns:
            return selectedColumns?.contains(col) ?? false
        case .rows, .cells:
            return false
        }
    }

    // Check if entire row is selected
    public func isRowSelected(_ row: Int) -> Bool {
        switch mode {
        case .entireSheet:
            return true
        case .rows:
            return selectedRows?.contains(row) ?? false
        case .columns, .cells:
            return false
        }
    }
}
