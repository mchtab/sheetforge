import SwiftUI
import AppKit
import SheetForgeCore
import SheetForgeUI

struct ContentView: View {
    @Binding var document: SheetForgeDocument
    @StateObject private var spreadsheetDocument: SpreadsheetDocument
    @State private var showFindReplace = false
    @State private var showCleanMode = false

    init(document: Binding<SheetForgeDocument>) {
        self._document = document
        self._spreadsheetDocument = StateObject(wrappedValue: SpreadsheetDocument(workbook: document.wrappedValue.workbook))
    }

    var body: some View {
        mainContent
            .withEditNotifications(spreadsheetDocument: spreadsheetDocument, document: $document)
            .withDataNotifications(spreadsheetDocument: spreadsheetDocument, document: $document)
            .withSheetNotifications(spreadsheetDocument: spreadsheetDocument, document: $document)
            .withUINotifications(spreadsheetDocument: spreadsheetDocument, showFindReplace: $showFindReplace, showCleanMode: $showCleanMode)
            .onChange(of: spreadsheetDocument.workbook.sheets.count) { _, _ in
                document.workbook = spreadsheetDocument.workbook
            }
            .sheet(isPresented: $showCleanMode) {
                CleanModePanel(document: spreadsheetDocument, isPresented: $showCleanMode)
            }
    }

    @ViewBuilder
    private var mainContent: some View {
        VStack(spacing: 0) {
            toolbarArea
            Divider()
            gridArea
            Divider()
            SheetTabBar(document: spreadsheetDocument)
        }
        .overlay(alignment: .top) {
            if showFindReplace {
                FindReplacePanel(
                    document: spreadsheetDocument,
                    isPresented: $showFindReplace
                )
                .padding(.top, 50)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder
    private var toolbarArea: some View {
        HStack {
            Text(selectionDescription)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 60)

            Divider()
                .frame(height: 20)

            TextField("Formula", text: formulaBinding)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))

            Spacer()

            statusInfo
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(NSColor.controlBackgroundColor))
    }

    @ViewBuilder
    private var statusInfo: some View {
        if let range = spreadsheetDocument.selection.range {
            let cellCount = (range.end.column - range.start.column + 1) * (range.end.row - range.start.row + 1)
            if cellCount > 1 {
                Text("\(cellCount) cells")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder
    private var gridArea: some View {
        SpreadsheetGridViewRepresentable(document: spreadsheetDocument)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var selectionDescription: String {
        spreadsheetDocument.selection.anchor?.description ?? "A1"
    }

    private var formulaBinding: Binding<String> {
        Binding(
            get: {
                guard let anchor = spreadsheetDocument.selection.anchor,
                      let sheet = spreadsheetDocument.activeSheet else {
                    return ""
                }
                return sheet.cell(at: anchor)
            },
            set: { newValue in
                guard let anchor = spreadsheetDocument.selection.anchor else { return }
                spreadsheetDocument.setCell(at: anchor, value: newValue)
                document.workbook = spreadsheetDocument.workbook
            }
        )
    }
}

// MARK: - UI Notifications

extension View {
    func withUINotifications(
        spreadsheetDocument: SpreadsheetDocument,
        showFindReplace: Binding<Bool>,
        showCleanMode: Binding<Bool>
    ) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .undoAction)) { _ in
                spreadsheetDocument.undo()
            }
            .onReceive(NotificationCenter.default.publisher(for: .redoAction)) { _ in
                spreadsheetDocument.redo()
            }
            .onReceive(NotificationCenter.default.publisher(for: .findAction)) { _ in
                withAnimation { showFindReplace.wrappedValue.toggle() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .cleanModeAction)) { _ in
                showCleanMode.wrappedValue = true
            }
    }
}

// MARK: - Edit Notifications

extension View {
    func withEditNotifications(
        spreadsheetDocument: SpreadsheetDocument,
        document: Binding<SheetForgeDocument>
    ) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .cutAction)) { _ in
                ContentViewActions.handleCut(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .copyAction)) { _ in
                ContentViewActions.handleCopy(spreadsheetDocument: spreadsheetDocument)
            }
            .onReceive(NotificationCenter.default.publisher(for: .pasteAction)) { _ in
                ContentViewActions.handlePaste(spreadsheetDocument: spreadsheetDocument, document: document, valuesOnly: false)
            }
            .onReceive(NotificationCenter.default.publisher(for: .pasteValuesAction)) { _ in
                ContentViewActions.handlePaste(spreadsheetDocument: spreadsheetDocument, document: document, valuesOnly: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: .selectAllAction)) { _ in
                ContentViewActions.handleSelectAll(spreadsheetDocument: spreadsheetDocument)
            }
            .onReceive(NotificationCenter.default.publisher(for: .fillDownAction)) { _ in
                ContentViewActions.handleFillDown(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .fillRightAction)) { _ in
                ContentViewActions.handleFillRight(spreadsheetDocument: spreadsheetDocument, document: document)
            }
    }
}

// MARK: - Data Notifications

extension View {
    func withDataNotifications(
        spreadsheetDocument: SpreadsheetDocument,
        document: Binding<SheetForgeDocument>
    ) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .insertRowAction)) { _ in
                ContentViewActions.handleInsertRow(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .insertColumnAction)) { _ in
                ContentViewActions.handleInsertColumn(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .deleteRowAction)) { _ in
                ContentViewActions.handleDeleteRow(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .deleteColumnAction)) { _ in
                ContentViewActions.handleDeleteColumn(spreadsheetDocument: spreadsheetDocument, document: document)
            }
            .onReceive(NotificationCenter.default.publisher(for: .sortAscendingAction)) { _ in
                ContentViewActions.handleSort(ascending: true, spreadsheetDocument: spreadsheetDocument)
            }
            .onReceive(NotificationCenter.default.publisher(for: .sortDescendingAction)) { _ in
                ContentViewActions.handleSort(ascending: false, spreadsheetDocument: spreadsheetDocument)
            }
    }
}

// MARK: - Sheet Notifications

extension View {
    func withSheetNotifications(
        spreadsheetDocument: SpreadsheetDocument,
        document: Binding<SheetForgeDocument>
    ) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .addSheetAction)) { _ in
                spreadsheetDocument.addSheet()
                document.wrappedValue.workbook = spreadsheetDocument.workbook
            }
            .onReceive(NotificationCenter.default.publisher(for: .duplicateSheetAction)) { _ in
                spreadsheetDocument.duplicateSheet(at: spreadsheetDocument.activeSheetIndex)
                document.wrappedValue.workbook = spreadsheetDocument.workbook
            }
            .onReceive(NotificationCenter.default.publisher(for: .deleteSheetAction)) { _ in
                spreadsheetDocument.deleteSheet(at: spreadsheetDocument.activeSheetIndex)
                document.wrappedValue.workbook = spreadsheetDocument.workbook
            }
    }
}

// MARK: - Clipboard State

/// Tracks pending cut operation for deferred clearing
struct ClipboardState {
    static var cutSource: (sheetIndex: Int, range: RangeAddress)?
    static var cutSourceAnchor: CellAddress?
}

// MARK: - Actions

enum ContentViewActions {
    @MainActor
    static func handleCut(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        handleCopy(spreadsheetDocument: spreadsheetDocument)
        // Store cut source for deferred clearing
        if let range = spreadsheetDocument.selection.range {
            ClipboardState.cutSource = (spreadsheetDocument.activeSheetIndex, range)
            ClipboardState.cutSourceAnchor = range.start
        }
    }

    @MainActor
    static func handleCopy(spreadsheetDocument: SpreadsheetDocument) {
        // Clear any pending cut
        ClipboardState.cutSource = nil
        ClipboardState.cutSourceAnchor = nil

        guard let range = spreadsheetDocument.selection.range,
              let sheet = spreadsheetDocument.activeSheet else { return }

        var lines: [String] = []
        for row in range.start.row...range.end.row {
            var cells: [String] = []
            for col in range.start.column...range.end.column {
                cells.append(sheet.cell(at: CellAddress(column: col, row: row)))
            }
            lines.append(cells.joined(separator: "\t"))
        }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }

    @MainActor
    static func handlePaste(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>, valuesOnly: Bool) {
        guard let anchor = spreadsheetDocument.selection.anchor,
              let text = NSPasteboard.general.string(forType: .string) else { return }

        var values = text.components(separatedBy: .newlines).map { $0.components(separatedBy: "\t") }
        guard !values.isEmpty, !values[0].isEmpty else { return }

        let pasteRows = values.count
        let pasteCols = values[0].count

        // Determine target range based on selection
        let selection = spreadsheetDocument.selection
        var targetRows = pasteRows
        var targetCols = pasteCols

        if let selRange = selection.range {
            let selRows = selRange.end.row - selRange.start.row + 1
            let selCols = selRange.end.column - selRange.start.column + 1

            // If selection is larger than paste data, tile to fill
            if selRows > pasteRows || selCols > pasteCols {
                targetRows = selRows
                targetCols = selCols
            }
        }

        // Calculate row/column offset for formula adjustment
        let rowDelta: Int
        let colDelta: Int
        if let cutAnchor = ClipboardState.cutSourceAnchor {
            rowDelta = anchor.row - cutAnchor.row
            colDelta = anchor.column - cutAnchor.column
        } else {
            // For copy-paste, assume source is clipboard anchor (we'll adjust based on paste position)
            rowDelta = 0
            colDelta = 0
        }

        // Build final values array with tiling and formula adjustment
        var finalValues: [[String]] = []
        for row in 0..<targetRows {
            var rowValues: [String] = []
            for col in 0..<targetCols {
                let sourceRow = row % pasteRows
                let sourceCol = col % pasteCols
                var value = values[sourceRow][sourceCol]

                // Adjust formula references (only for formulas, skip if values-only paste)
                if !valuesOnly && value.hasPrefix("=") {
                    let actualRowDelta = rowDelta + row - (row % pasteRows)
                    let actualColDelta = colDelta + col - (col % pasteCols)
                    value = adjustFormulaReferences(value, rowDelta: actualRowDelta, colDelta: actualColDelta)
                } else if valuesOnly {
                    // For paste values only, get calculated value instead of formula
                    if value.hasPrefix("="), let sheet = spreadsheetDocument.activeSheet {
                        // If pasting from cut source on same sheet, get the display value
                        let addr = CellAddress(column: sourceCol + (ClipboardState.cutSourceAnchor?.column ?? 0),
                                              row: sourceRow + (ClipboardState.cutSourceAnchor?.row ?? 0))
                        value = spreadsheetDocument.getDisplayValue(at: addr)
                    }
                }

                rowValues.append(value)
            }
            finalValues.append(rowValues)
        }

        let range = RangeAddress(
            start: anchor,
            end: CellAddress(column: anchor.column + targetCols - 1, row: anchor.row + targetRows - 1)
        )

        spreadsheetDocument.setCells(in: range, values: finalValues)

        // Clear cut source if this was a cut operation
        if let cutSource = ClipboardState.cutSource {
            // Only clear if we haven't pasted to the same location
            let sameLocation = cutSource.sheetIndex == spreadsheetDocument.activeSheetIndex &&
                              cutSource.range.start == anchor
            if !sameLocation {
                // Clear the original cut source
                var emptyValues: [[String]] = []
                for _ in cutSource.range.start.row...cutSource.range.end.row {
                    emptyValues.append(Array(repeating: "", count: cutSource.range.end.column - cutSource.range.start.column + 1))
                }
                spreadsheetDocument.setCells(in: cutSource.range, values: emptyValues)
            }
            ClipboardState.cutSource = nil
            ClipboardState.cutSourceAnchor = nil
        }

        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleSelectAll(spreadsheetDocument: SpreadsheetDocument) {
        guard let sheet = spreadsheetDocument.activeSheet else { return }
        spreadsheetDocument.selection = CellSelection(
            anchor: CellAddress(column: 0, row: 0),
            extent: CellAddress(column: max(0, sheet.columnCount - 1), row: max(0, sheet.rowCount - 1))
        )
    }

    @MainActor
    static func handleInsertRow(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let anchor = spreadsheetDocument.selection.anchor else { return }
        let op = InsertRowsOp(sheetIndex: spreadsheetDocument.activeSheetIndex, startRow: anchor.row, count: 1)
        try? spreadsheetDocument.opHistory.execute(op, on: spreadsheetDocument.workbook)
        spreadsheetDocument.recalculate()
        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleInsertColumn(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let anchor = spreadsheetDocument.selection.anchor else { return }
        let op = InsertColumnsOp(sheetIndex: spreadsheetDocument.activeSheetIndex, startColumn: anchor.column, count: 1)
        try? spreadsheetDocument.opHistory.execute(op, on: spreadsheetDocument.workbook)
        spreadsheetDocument.recalculate()
        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleDeleteRow(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let anchor = spreadsheetDocument.selection.anchor else { return }
        let op = DeleteRowsOp.capturing(sheetIndex: spreadsheetDocument.activeSheetIndex, startRow: anchor.row, count: 1, from: spreadsheetDocument.workbook)
        try? spreadsheetDocument.opHistory.execute(op, on: spreadsheetDocument.workbook)
        spreadsheetDocument.recalculate()
        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleDeleteColumn(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let anchor = spreadsheetDocument.selection.anchor else { return }
        let op = DeleteColumnsOp.capturing(sheetIndex: spreadsheetDocument.activeSheetIndex, startColumn: anchor.column, count: 1, from: spreadsheetDocument.workbook)
        try? spreadsheetDocument.opHistory.execute(op, on: spreadsheetDocument.workbook)
        spreadsheetDocument.recalculate()
        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleSort(ascending: Bool, spreadsheetDocument: SpreadsheetDocument) {
        guard let anchor = spreadsheetDocument.selection.anchor else { return }
        let op = SortOp.capturing(sheetIndex: spreadsheetDocument.activeSheetIndex, column: anchor.column, ascending: ascending, from: spreadsheetDocument.workbook)
        try? spreadsheetDocument.opHistory.execute(op, on: spreadsheetDocument.workbook)
        spreadsheetDocument.objectWillChange.send()
    }

    @MainActor
    static func handleFillDown(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let range = spreadsheetDocument.selection.range,
              let sheet = spreadsheetDocument.activeSheet,
              range.end.row > range.start.row else { return }

        // Fill down: copy top row to all rows below
        for col in range.start.column...range.end.column {
            let sourceValue = sheet.cell(at: CellAddress(column: col, row: range.start.row))

            for row in (range.start.row + 1)...range.end.row {
                let value: String
                if sourceValue.hasPrefix("=") {
                    // Adjust formula references
                    let rowDelta = row - range.start.row
                    value = adjustFormulaReferences(sourceValue, rowDelta: rowDelta, colDelta: 0)
                } else {
                    value = sourceValue
                }
                spreadsheetDocument.setCell(at: CellAddress(column: col, row: row), value: value)
            }
        }

        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }

    @MainActor
    static func handleFillRight(spreadsheetDocument: SpreadsheetDocument, document: Binding<SheetForgeDocument>) {
        guard let range = spreadsheetDocument.selection.range,
              let sheet = spreadsheetDocument.activeSheet,
              range.end.column > range.start.column else { return }

        // Fill right: copy leftmost column to all columns to the right
        for row in range.start.row...range.end.row {
            let sourceValue = sheet.cell(at: CellAddress(column: range.start.column, row: row))

            for col in (range.start.column + 1)...range.end.column {
                let value: String
                if sourceValue.hasPrefix("=") {
                    // Adjust formula references
                    let colDelta = col - range.start.column
                    value = adjustFormulaReferences(sourceValue, rowDelta: 0, colDelta: colDelta)
                } else {
                    value = sourceValue
                }
                spreadsheetDocument.setCell(at: CellAddress(column: col, row: row), value: value)
            }
        }

        spreadsheetDocument.objectWillChange.send()
        document.wrappedValue.workbook = spreadsheetDocument.workbook
    }
}

#Preview {
    ContentView(document: .constant(SheetForgeDocument()))
}
