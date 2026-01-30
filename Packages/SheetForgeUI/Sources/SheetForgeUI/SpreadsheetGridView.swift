import AppKit
import SwiftUI
import SheetForgeCore

// MARK: - Formula Reference Highlighting

/// Represents a cell/range reference found in a formula, with its text position and assigned color
public struct FormulaReference: Equatable {
    public let range: RangeAddress      // The cell or range referenced
    public let textRange: NSRange       // Position in the formula text
    public let colorIndex: Int          // Index into the color palette
    public let sheetName: String?       // Sheet name if cross-sheet reference

    public init(range: RangeAddress, textRange: NSRange, colorIndex: Int, sheetName: String? = nil) {
        self.range = range
        self.textRange = textRange
        self.colorIndex = colorIndex
        self.sheetName = sheetName
    }
}

/// Colors used for formula reference highlighting (Excel-like palette)
public let formulaReferenceColors: [NSColor] = [
    NSColor(red: 0.0, green: 0.4, blue: 0.8, alpha: 0.3),   // Blue
    NSColor(red: 0.8, green: 0.0, blue: 0.4, alpha: 0.3),   // Magenta
    NSColor(red: 0.0, green: 0.6, blue: 0.3, alpha: 0.3),   // Green
    NSColor(red: 0.8, green: 0.4, blue: 0.0, alpha: 0.3),   // Orange
    NSColor(red: 0.5, green: 0.0, blue: 0.8, alpha: 0.3),   // Purple
    NSColor(red: 0.0, green: 0.6, blue: 0.6, alpha: 0.3),   // Teal
    NSColor(red: 0.6, green: 0.4, blue: 0.2, alpha: 0.3),   // Brown
    NSColor(red: 0.4, green: 0.4, blue: 0.8, alpha: 0.3),   // Slate
]

/// Border colors (more opaque) for formula references
public let formulaReferenceBorderColors: [NSColor] = [
    NSColor(red: 0.0, green: 0.4, blue: 0.8, alpha: 0.8),
    NSColor(red: 0.8, green: 0.0, blue: 0.4, alpha: 0.8),
    NSColor(red: 0.0, green: 0.6, blue: 0.3, alpha: 0.8),
    NSColor(red: 0.8, green: 0.4, blue: 0.0, alpha: 0.8),
    NSColor(red: 0.5, green: 0.0, blue: 0.8, alpha: 0.8),
    NSColor(red: 0.0, green: 0.6, blue: 0.6, alpha: 0.8),
    NSColor(red: 0.6, green: 0.4, blue: 0.2, alpha: 0.8),
    NSColor(red: 0.4, green: 0.4, blue: 0.8, alpha: 0.8),
]

/// Extract cell/range references from a formula string with their positions
public func extractFormulaReferences(from formula: String) -> [FormulaReference] {
    var references: [FormulaReference] = []
    var colorIndex = 0

    // Pattern matches: Sheet!A1:B2, Sheet!A1, A1:B2, A1
    // Also handles quoted sheet names: 'Sheet Name'!A1
    let pattern = #"(?:(?:'[^']+!'|[A-Za-z_][A-Za-z0-9_]*!))?(\$?[A-Z]+\$?\d+)(?::(\$?[A-Z]+\$?\d+))?"#

    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
        return references
    }

    let nsFormula = formula as NSString
    let matches = regex.matches(in: formula, options: [], range: NSRange(location: 0, length: nsFormula.length))

    for match in matches {
        let fullRange = match.range
        let fullText = nsFormula.substring(with: fullRange)

        // Parse the reference
        var sheetName: String? = nil
        var cellPart = fullText

        // Check for sheet prefix
        if let exclamIndex = fullText.firstIndex(of: "!") {
            var sheet = String(fullText[..<exclamIndex])
            // Remove quotes from sheet name if present
            if sheet.hasPrefix("'") && sheet.hasSuffix("'") {
                sheet = String(sheet.dropFirst().dropLast())
            }
            sheetName = sheet
            cellPart = String(fullText[fullText.index(after: exclamIndex)...])
        }

        // Parse cell reference(s)
        let parts = cellPart.split(separator: ":")
        let startStr = String(parts[0]).replacingOccurrences(of: "$", with: "")

        guard let startAddr = CellAddress(startStr) else { continue }

        let endAddr: CellAddress
        if parts.count > 1 {
            let endStr = String(parts[1]).replacingOccurrences(of: "$", with: "")
            guard let addr = CellAddress(endStr) else { continue }
            endAddr = addr
        } else {
            endAddr = startAddr
        }

        let rangeAddr = RangeAddress(
            sheetName: sheetName,
            start: CellAddress(
                column: min(startAddr.column, endAddr.column),
                row: min(startAddr.row, endAddr.row)
            ),
            end: CellAddress(
                column: max(startAddr.column, endAddr.column),
                row: max(startAddr.row, endAddr.row)
            )
        )

        references.append(FormulaReference(
            range: rangeAddr,
            textRange: fullRange,
            colorIndex: colorIndex % formulaReferenceColors.count,
            sheetName: sheetName
        ))

        colorIndex += 1
    }

    return references
}

/// Custom text field that forwards special keys to the grid view
class CellTextField: NSTextField {
    weak var gridView: SpreadsheetGridView?

    override func keyDown(with event: NSEvent) {
        let isShift = event.modifierFlags.contains(.shift)

        switch event.keyCode {
        case 36: // Return
            if isShift {
                gridView?.commitEditAndMoveUp()
            } else {
                gridView?.commitEditAndMoveDown()
            }
        case 48: // Tab
            if isShift {
                gridView?.commitEditAndMoveLeft()
            } else {
                gridView?.commitEditAndMoveRight()
            }
        case 53: // Escape - cancel edit
            gridView?.cancelEdit()
        case 118: // F4 - toggle absolute reference
            toggleAbsoluteReference()
        default:
            super.keyDown(with: event)
            // Update formula references after key processing (caret may have moved)
            DispatchQueue.main.async { [weak self] in
                self?.gridView?.updateFormulaReferences()
            }
        }
    }

    /// Toggle absolute reference at cursor position (A1 → $A$1 → A$1 → $A1 → A1)
    private func toggleAbsoluteReference() {
        guard let editor = currentEditor() as? NSTextView else { return }

        let text = editor.string
        let cursorPos = editor.selectedRange().location

        // Pattern to find cell reference at or near cursor
        let pattern = #"\$?[A-Z]+\$?\d+"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return }

        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))

        // Find the reference that contains or is adjacent to cursor
        for match in matches {
            let range = match.range
            // Check if cursor is inside or just after this reference
            if cursorPos >= range.location && cursorPos <= range.location + range.length + 1 {
                let refText = nsText.substring(with: range)
                let newRef = cycleReferenceMode(refText)

                // Replace the reference
                editor.replaceCharacters(in: range, with: newRef)

                // Restore cursor position
                let newPos = min(cursorPos, range.location + newRef.count)
                editor.setSelectedRange(NSRange(location: newPos, length: 0))

                // Update formula references
                gridView?.updateFormulaReferences()
                return
            }
        }
    }

    /// Cycle through reference modes: A1 → $A$1 → A$1 → $A1 → A1
    private func cycleReferenceMode(_ ref: String) -> String {
        // Parse current state
        let hasColDollar = ref.hasPrefix("$")
        var remaining = hasColDollar ? String(ref.dropFirst()) : ref

        // Find where digits start
        var colPart = ""
        var rowPart = ""
        var hasRowDollar = false

        for (i, char) in remaining.enumerated() {
            if char == "$" {
                hasRowDollar = true
            } else if char.isNumber {
                rowPart = String(remaining[remaining.index(remaining.startIndex, offsetBy: i)...])
                if rowPart.hasPrefix("$") {
                    hasRowDollar = true
                    rowPart = String(rowPart.dropFirst())
                }
                break
            } else {
                colPart.append(char)
            }
        }

        // Cycle through modes:
        // A1 (neither) → $A$1 (both) → A$1 (row only) → $A1 (col only) → A1
        let newColDollar: Bool
        let newRowDollar: Bool

        switch (hasColDollar, hasRowDollar) {
        case (false, false): // A1 → $A$1
            newColDollar = true
            newRowDollar = true
        case (true, true):   // $A$1 → A$1
            newColDollar = false
            newRowDollar = true
        case (false, true):  // A$1 → $A1
            newColDollar = true
            newRowDollar = false
        case (true, false):  // $A1 → A1
            newColDollar = false
            newRowDollar = false
        }

        // Build new reference
        var result = ""
        if newColDollar { result += "$" }
        result += colPart
        if newRowDollar { result += "$" }
        result += rowPart
        return result
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        // Update formula references after click (caret may have moved)
        DispatchQueue.main.async { [weak self] in
            self?.gridView?.updateFormulaReferences()
        }
    }
}

/// The scrollable content view that draws the grid cells
public class GridContentView: NSView {
    weak var gridView: SpreadsheetGridView?

    // Fixed header sizes
    private let headerHeight: CGFloat = 24
    private let rowHeaderWidth: CGFloat = 50

    // Default cell sizes (used when no metadata available)
    private let defaultCellWidth: CGFloat = 100
    private let defaultCellHeight: CGFloat = 24

    // Edge detection threshold for resize
    private let edgeThreshold: CGFloat = 4

    // Resize state
    private var isResizingColumn: Bool = false
    private var isResizingRow: Bool = false
    private var resizeColumnIndex: Int = -1
    private var resizeRowIndex: Int = -1
    private var resizeStartX: CGFloat = 0
    private var resizeStartY: CGFloat = 0
    private var resizeOriginalSize: CGFloat = 0

    public override var isFlipped: Bool { true }

    private var trackingArea: NSTrackingArea?

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existingArea = trackingArea {
            removeTrackingArea(existingArea)
        }
        trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea!)
    }

    // MARK: - Dynamic Sizing Helpers

    /// Check if column is hidden
    private func isColumnHidden(_ index: Int) -> Bool {
        return gridView?.document?.activeSheet?.isColumnHidden(index) ?? false
    }

    /// Check if row is hidden
    private func isRowHidden(_ index: Int) -> Bool {
        return gridView?.document?.activeSheet?.isRowHidden(index) ?? false
    }

    /// Get width of a specific column (0 if hidden)
    private func columnWidth(at index: Int) -> CGFloat {
        guard let sheet = gridView?.document?.activeSheet else { return defaultCellWidth }
        if sheet.isColumnHidden(index) { return 0 }
        return CGFloat(sheet.columnWidth(at: index))
    }

    /// Get height of a specific row (0 if hidden)
    private func rowHeight(at index: Int) -> CGFloat {
        guard let sheet = gridView?.document?.activeSheet else { return defaultCellHeight }
        if sheet.isRowHidden(index) { return 0 }
        return CGFloat(sheet.rowHeight(at: index))
    }

    /// Get X position of column start (skipping hidden columns)
    private func columnStartX(at index: Int) -> CGFloat {
        var x = rowHeaderWidth
        for col in 0..<index {
            x += columnWidth(at: col)
        }
        return x
    }

    /// Get Y position of row start (skipping hidden rows)
    private func rowStartY(at index: Int) -> CGFloat {
        var y = headerHeight
        for row in 0..<index {
            y += rowHeight(at: row)
        }
        return y
    }

    /// Find column index at X position (skipping hidden)
    private func columnAt(x: CGFloat) -> Int {
        var currentX = rowHeaderWidth
        var col = 0
        let maxCols = max(gridView?.document?.activeSheet?.columnCount ?? 26, 26) + 100
        while currentX < x && col < maxCols {
            let width = columnWidth(at: col)
            if width > 0 {
                currentX += width
                if currentX >= x { break }
            }
            col += 1
        }
        return col
    }

    /// Find row index at Y position (skipping hidden)
    private func rowAt(y: CGFloat) -> Int {
        var currentY = headerHeight
        var row = 0
        let maxRows = max(gridView?.document?.activeSheet?.rowCount ?? 100, 100) + 100
        while currentY < y && row < maxRows {
            let height = rowHeight(at: row)
            if height > 0 {
                currentY += height
                if currentY >= y { break }
            }
            row += 1
        }
        return row
    }

    /// Check if X position is near column edge
    private func isNearColumnEdge(x: CGFloat) -> Int? {
        let maxCols = max(gridView?.document?.activeSheet?.columnCount ?? 26, 26)
        var currentX = rowHeaderWidth

        for col in 0..<maxCols {
            let width = columnWidth(at: col)
            if width > 0 {
                currentX += width
                if abs(x - currentX) <= edgeThreshold {
                    return col
                }
                if currentX > x + edgeThreshold { break }
            }
        }
        return nil
    }

    /// Check if Y position is near row edge
    private func isNearRowEdge(y: CGFloat) -> Int? {
        let maxRows = max(gridView?.document?.activeSheet?.rowCount ?? 100, 100)
        var currentY = headerHeight

        for row in 0..<maxRows {
            currentY += rowHeight(at: row)
            if abs(y - currentY) <= edgeThreshold {
                return row
            }
            if currentY > y + edgeThreshold { break }
        }
        return nil
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }
        guard let document = gridView?.document,
              let sheet = document.activeSheet else { return }

        // Background
        context.setFillColor(NSColor.white.cgColor)
        context.fill(dirtyRect)

        let cols = max(sheet.columnCount, 26)
        let rows = max(sheet.rowCount, 100)

        // Calculate visible range from dirty rect (using dynamic sizing)
        let startCol = max(0, columnAt(x: dirtyRect.minX))
        let endCol = min(cols, columnAt(x: dirtyRect.maxX) + 1)
        let startRow = max(0, rowAt(y: dirtyRect.minY))
        let endRow = min(rows, rowAt(y: dirtyRect.maxY) + 1)

        // Draw column headers (fixed at top of visible area)
        let visibleRect = visibleRect
        let selection = document.selection

        context.setFillColor(NSColor.windowBackgroundColor.cgColor)
        context.fill(CGRect(x: visibleRect.minX, y: visibleRect.minY, width: visibleRect.width, height: headerHeight))

        for col in startCol..<endCol {
            let x = columnStartX(at: col)
            let width = columnWidth(at: col)
            let headerRect = CGRect(x: x, y: visibleRect.minY, width: width, height: headerHeight)

            // Highlight selected column header
            if selection.isColumnSelected(col) || selection.mode == .entireSheet {
                context.setFillColor(NSColor.selectedContentBackgroundColor.withAlphaComponent(0.4).cgColor)
                context.fill(headerRect)
            }

            let letter = columnLetter(for: col)
            let isSelected = selection.isColumnSelected(col) || selection.mode == .entireSheet
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: isSelected ? .semibold : .medium),
                .foregroundColor: isSelected ? NSColor.labelColor : NSColor.secondaryLabelColor
            ]
            let size = letter.size(withAttributes: attrs)
            let textRect = CGRect(
                x: headerRect.midX - size.width / 2,
                y: headerRect.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
            letter.draw(in: textRect, withAttributes: attrs)

            context.setStrokeColor(NSColor.separatorColor.cgColor)
            context.setLineWidth(0.5)
            context.stroke(headerRect)
        }

        // Draw row headers (fixed at left of visible area)
        context.setFillColor(NSColor.windowBackgroundColor.cgColor)
        context.fill(CGRect(x: visibleRect.minX, y: headerHeight, width: rowHeaderWidth, height: visibleRect.height - headerHeight))

        for row in startRow..<endRow {
            let y = rowStartY(at: row)
            let height = rowHeight(at: row)
            let headerRect = CGRect(x: visibleRect.minX, y: y, width: rowHeaderWidth, height: height)

            // Highlight selected row header
            if selection.isRowSelected(row) || selection.mode == .entireSheet {
                context.setFillColor(NSColor.selectedContentBackgroundColor.withAlphaComponent(0.4).cgColor)
                context.fill(headerRect)
            }

            let rowNum = "\(row + 1)"
            let isSelected = selection.isRowSelected(row) || selection.mode == .entireSheet
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: isSelected ? .semibold : .medium),
                .foregroundColor: isSelected ? NSColor.labelColor : NSColor.secondaryLabelColor
            ]
            let size = rowNum.size(withAttributes: attrs)
            let textRect = CGRect(
                x: headerRect.midX - size.width / 2,
                y: headerRect.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
            rowNum.draw(in: textRect, withAttributes: attrs)

            context.setStrokeColor(NSColor.separatorColor.cgColor)
            context.setLineWidth(0.5)
            context.stroke(headerRect)
        }

        // Draw cells
        for row in startRow..<endRow {
            for col in startCol..<endCol {
                let x = columnStartX(at: col)
                let y = rowStartY(at: row)
                let width = columnWidth(at: col)
                let height = rowHeight(at: row)
                let cellRect = CGRect(x: x, y: y, width: width, height: height)

                // Cell background (white)
                context.setFillColor(NSColor.white.cgColor)
                context.fill(cellRect)

                // Cell border
                context.setStrokeColor(NSColor.separatorColor.cgColor)
                context.setLineWidth(0.5)
                context.stroke(cellRect)

                // Selection highlight (supports cells, columns, rows, entire sheet)
                let selection = document.selection
                let totalRows = max(sheet.rowCount, 100)
                let totalCols = max(sheet.columnCount, 26)
                if selection.contains(column: col, row: row, totalRows: totalRows, totalCols: totalCols) {
                    context.setFillColor(NSColor.selectedContentBackgroundColor.withAlphaComponent(0.3).cgColor)
                    context.fill(cellRect)
                }

                // Search match highlight
                let address = CellAddress(column: col, row: row)
                let searchMatches = document.searchMatches
                let currentMatchIndex = document.currentSearchMatchIndex
                if let matchIndex = searchMatches.firstIndex(of: address) {
                    if matchIndex == currentMatchIndex {
                        // Current match - distinct blue highlight
                        context.setFillColor(NSColor.systemBlue.withAlphaComponent(0.35).cgColor)
                        context.fill(cellRect)
                        // Draw border for current match
                        context.setStrokeColor(NSColor.systemBlue.cgColor)
                        context.setLineWidth(2.0)
                        context.stroke(cellRect.insetBy(dx: 1, dy: 1))
                    } else {
                        // Other matches - subtle yellow highlight
                        context.setFillColor(NSColor.systemYellow.withAlphaComponent(0.4).cgColor)
                        context.fill(cellRect)
                    }
                }

                // Cell content (skip if this cell is being edited)
                if gridView?.editingAddress == address {
                    continue
                }

                let displayValue = document.getDisplayValue(at: address)
                if !displayValue.isEmpty {
                    let isError = displayValue.hasPrefix("#")
                    let textColor: NSColor = isError ? .systemRed : .labelColor
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
                        .foregroundColor: textColor
                    ]
                    let textRect = cellRect.insetBy(dx: 4, dy: 4)
                    displayValue.draw(in: textRect, withAttributes: attrs)
                }
            }
        }

        // Draw corner cell (top-left) - click to select all
        let cornerRect = CGRect(x: visibleRect.minX, y: visibleRect.minY, width: rowHeaderWidth, height: headerHeight)
        if selection.mode == .entireSheet {
            context.setFillColor(NSColor.selectedContentBackgroundColor.withAlphaComponent(0.5).cgColor)
        } else {
            context.setFillColor(NSColor.windowBackgroundColor.cgColor)
        }
        context.fill(cornerRect)
        context.setStrokeColor(NSColor.separatorColor.cgColor)
        context.stroke(cornerRect)

        // Draw select-all indicator (small triangle or square)
        let indicatorSize: CGFloat = 6
        let indicatorRect = CGRect(
            x: cornerRect.midX - indicatorSize / 2,
            y: cornerRect.midY - indicatorSize / 2,
            width: indicatorSize,
            height: indicatorSize
        )
        context.setFillColor(NSColor.secondaryLabelColor.cgColor)
        context.fill(indicatorRect)

        // Draw formula reference highlights if editing a formula
        if let gridView = gridView, gridView.isEditingFormula {
            let references = gridView.currentFormulaReferences
            let activeIndex = gridView.activeReferenceIndex

            for (i, ref) in references.enumerated() {
                // Only draw references for current sheet (no sheet name = current sheet)
                if ref.sheetName != nil { continue }

                let colorIndex = ref.colorIndex % formulaReferenceColors.count
                let fillColor = formulaReferenceColors[colorIndex]
                let borderColor = formulaReferenceBorderColors[colorIndex]

                // Calculate the rectangle for this range using dynamic sizing
                let minCol = ref.range.start.column
                let maxCol = ref.range.end.column
                let minRow = ref.range.start.row
                let maxRow = ref.range.end.row

                let x = columnStartX(at: minCol)
                let y = rowStartY(at: minRow)
                let endX = columnStartX(at: maxCol) + columnWidth(at: maxCol)
                let endY = rowStartY(at: maxRow) + rowHeight(at: maxRow)
                let width = endX - x
                let height = endY - y

                let rangeRect = CGRect(x: x, y: y, width: width, height: height)

                // Fill with highlight color
                context.setFillColor(fillColor.cgColor)
                context.fill(rangeRect)

                // Draw border (thicker if this is the active reference)
                let lineWidth: CGFloat = (i == activeIndex) ? 2.5 : 1.5
                context.setStrokeColor(borderColor.cgColor)
                context.setLineWidth(lineWidth)
                context.stroke(rangeRect)
            }
        }

        // Draw fill handle if a cell selection exists and not editing formula
        if let gridView = gridView, !gridView.isEditingFormula {
            let selection = document.selection
            if selection.mode == .cells, let range = selection.range {
                // Calculate the bottom-right corner of the selection
                let bottomRightX = columnStartX(at: range.end.column) + columnWidth(at: range.end.column)
                let bottomRightY = rowStartY(at: range.end.row) + rowHeight(at: range.end.row)

                let handleSize: CGFloat = 6
                let handleRect = CGRect(
                    x: bottomRightX - handleSize / 2,
                    y: bottomRightY - handleSize / 2,
                    width: handleSize,
                    height: handleSize
                )

                // Draw fill handle
                context.setFillColor(NSColor.selectedContentBackgroundColor.cgColor)
                context.fill(handleRect)
                context.setStrokeColor(NSColor.white.cgColor)
                context.setLineWidth(1.0)
                context.stroke(handleRect)
            }
        }
    }

    private func columnLetter(for index: Int) -> String {
        var result = ""
        var col = index + 1
        while col > 0 {
            let rem = (col - 1) % 26
            result = String(UnicodeScalar(65 + rem)!) + result
            col = (col - 1) / 26
        }
        return result
    }

    // MARK: - Mouse Handling

    /// Hit test result for determining what area was clicked
    enum HitArea {
        case corner          // Top-left corner (select all)
        case columnHeader(Int)   // Column header (select column)
        case rowHeader(Int)      // Row header (select row)
        case cell(CellAddress)   // Cell area
        case fillHandle      // Fill handle at bottom-right of selection
        case none
    }

    // Fill handle state
    private var isFillDragging: Bool = false
    private var fillDragDirection: FillDirection = .none
    private var fillSourceRange: RangeAddress?
    private var fillPreviewEndAddress: CellAddress?

    enum FillDirection {
        case none
        case down
        case right
    }

    private func hitTest(point: CGPoint) -> HitArea {
        let visibleRect = visibleRect

        // Check fill handle first (small target, should be checked before general cell area)
        if let range = gridView?.document?.selection.range,
           gridView?.document?.selection.mode == .cells {
            let bottomRightX = columnStartX(at: range.end.column) + columnWidth(at: range.end.column)
            let bottomRightY = rowStartY(at: range.end.row) + rowHeight(at: range.end.row)
            let handleSize: CGFloat = 8  // Slightly larger hit area than visual size

            let handleRect = CGRect(
                x: bottomRightX - handleSize / 2,
                y: bottomRightY - handleSize / 2,
                width: handleSize,
                height: handleSize
            )

            if handleRect.contains(point) {
                return .fillHandle
            }
        }

        // Check corner
        if point.x >= visibleRect.minX && point.x < visibleRect.minX + rowHeaderWidth &&
           point.y >= visibleRect.minY && point.y < visibleRect.minY + headerHeight {
            return .corner
        }

        // Check column headers
        if point.y >= visibleRect.minY && point.y < visibleRect.minY + headerHeight {
            if point.x >= rowHeaderWidth {
                let col = columnAt(x: point.x)
                return .columnHeader(col)
            }
        }

        // Check row headers
        if point.x >= visibleRect.minX && point.x < visibleRect.minX + rowHeaderWidth {
            if point.y >= headerHeight {
                let row = rowAt(y: point.y)
                return .rowHeader(row)
            }
        }

        // Check cell area
        if point.x >= rowHeaderWidth && point.y >= headerHeight {
            let col = columnAt(x: point.x)
            let row = rowAt(y: point.y)
            return .cell(CellAddress(column: col, row: row))
        }

        return .none
    }

    // Track selection anchor for shift-click extension
    private var selectionAnchorColumn: Int?
    private var selectionAnchorRow: Int?
    private var dragStartColumn: Int?  // For column drag reorder
    private var isDraggingColumn: Bool = false

    // Autoscroll state for drag selection near edges
    private var autoscrollTimer: Timer?
    private var autoscrollDirection: (dx: CGFloat, dy: CGFloat) = (0, 0)
    private let autoscrollEdgeInset: CGFloat = 30.0  // Distance from edge to trigger autoscroll
    private let autoscrollSpeed: CGFloat = 20.0     // Pixels per timer tick

    public override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let hitArea = hitTest(point: location)
        let isShift = event.modifierFlags.contains(.shift)
        let isCmd = event.modifierFlags.contains(.command)

        // Check for column edge resize in header area
        if location.y >= visibleRect.minY && location.y < visibleRect.minY + headerHeight {
            if let colIndex = isNearColumnEdge(x: location.x) {
                // Double-click to auto-fit
                if event.clickCount == 2 {
                    autoFitColumn(at: colIndex)
                    return
                }
                // Start column resize drag
                isResizingColumn = true
                resizeColumnIndex = colIndex
                resizeStartX = location.x
                resizeOriginalSize = columnWidth(at: colIndex)
                return
            }
        }

        // Check for row edge resize in row header area
        if location.x >= visibleRect.minX && location.x < visibleRect.minX + rowHeaderWidth {
            if let rowIndex = isNearRowEdge(y: location.y) {
                // Double-click to auto-fit
                if event.clickCount == 2 {
                    autoFitRow(at: rowIndex)
                    return
                }
                // Start row resize drag
                isResizingRow = true
                resizeRowIndex = rowIndex
                resizeStartY = location.y
                resizeOriginalSize = rowHeight(at: rowIndex)
                return
            }
        }

        // Commit any existing edit first (unless editing formula and clicking a cell)
        if case .cell(_) = hitArea {
            // Formula editing handled below
        } else {
            gridView?.commitEdit()
        }

        switch hitArea {
        case .corner:
            // Select entire sheet
            gridView?.document?.selection = CellSelection.entireSheet()
            selectionAnchorColumn = nil
            selectionAnchorRow = nil
            needsDisplay = true
            window?.makeFirstResponder(gridView)

        case .columnHeader(let col):
            gridView?.commitEdit()
            handleColumnHeaderClick(col, isShift: isShift, isCmd: isCmd)
            dragStartColumn = col  // Prepare for potential drag
            needsDisplay = true
            window?.makeFirstResponder(gridView)

        case .rowHeader(let row):
            gridView?.commitEdit()
            handleRowHeaderClick(row, isShift: isShift, isCmd: isCmd)
            needsDisplay = true
            window?.makeFirstResponder(gridView)

        case .cell(let address):
            // If we're editing a formula and click a cell, insert/extend reference
            if let gridView = gridView, gridView.isEditingFormula {
                if isShift && gridView.formulaReferenceStart != nil {
                    // Shift-click extends the last reference to a range
                    gridView.extendCellReference(to: address)
                } else {
                    // Normal click inserts a new reference
                    gridView.insertCellReference(address)
                }
                return
            }

            gridView?.commitEdit()

            // Double-click to enter edit mode
            if event.clickCount == 2 {
                gridView?.document?.selection = CellSelection(anchor: address, extent: address)
                gridView?.startEditing(at: address, clearContent: false)
                return
            }

            if isShift, gridView?.document?.selection.anchor != nil {
                // Shift-click extends selection
                gridView?.document?.selection.extent = address
            } else {
                gridView?.document?.selection = CellSelection(anchor: address, extent: address)
            }
            selectionAnchorColumn = nil
            selectionAnchorRow = nil
            needsDisplay = true
            window?.makeFirstResponder(gridView)

        case .fillHandle:
            // Start fill drag
            gridView?.commitEdit()
            if let range = gridView?.document?.selection.range {
                isFillDragging = true
                fillSourceRange = range
                fillDragDirection = .none
                fillPreviewEndAddress = nil
            }
            window?.makeFirstResponder(gridView)

        case .none:
            break
        }
    }

    private func handleColumnHeaderClick(_ col: Int, isShift: Bool, isCmd: Bool) {
        guard let document = gridView?.document else { return }

        if isShift, let anchor = selectionAnchorColumn {
            // Extend column selection from anchor
            let minCol = min(anchor, col)
            let maxCol = max(anchor, col)
            document.selection = CellSelection.columns(minCol...maxCol)
        } else if isCmd {
            // Toggle additive selection (simplified: just switch to this column)
            // For full additive selection, would need to track multiple ranges
            document.selection = CellSelection.columns(col...col)
            selectionAnchorColumn = col
        } else {
            // Normal click: select single column
            document.selection = CellSelection.columns(col...col)
            selectionAnchorColumn = col
        }
    }

    private func handleRowHeaderClick(_ row: Int, isShift: Bool, isCmd: Bool) {
        guard let document = gridView?.document else { return }

        if isShift, let anchor = selectionAnchorRow {
            // Extend row selection from anchor
            let minRow = min(anchor, row)
            let maxRow = max(anchor, row)
            document.selection = CellSelection.rows(minRow...maxRow)
        } else if isCmd {
            // Toggle additive selection
            document.selection = CellSelection.rows(row...row)
            selectionAnchorRow = row
        } else {
            // Normal click: select single row
            document.selection = CellSelection.rows(row...row)
            selectionAnchorRow = row
        }
    }

    // MARK: - Autoscroll Support

    private func startAutoscroll(dx: CGFloat, dy: CGFloat) {
        autoscrollDirection = (dx, dy)
        if autoscrollTimer == nil {
            autoscrollTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                self?.performAutoscroll()
            }
        }
    }

    private func stopAutoscroll() {
        autoscrollTimer?.invalidate()
        autoscrollTimer = nil
        autoscrollDirection = (0, 0)
    }

    private func performAutoscroll() {
        guard let scrollView = enclosingScrollView else { return }

        let clipView = scrollView.contentView
        var newOrigin = clipView.bounds.origin
        newOrigin.x += autoscrollDirection.dx
        newOrigin.y += autoscrollDirection.dy

        // Clamp to document bounds
        let maxX = max(0, frame.width - clipView.bounds.width)
        let maxY = max(0, frame.height - clipView.bounds.height)
        newOrigin.x = max(0, min(maxX, newOrigin.x))
        newOrigin.y = max(0, min(maxY, newOrigin.y))

        clipView.setBoundsOrigin(newOrigin)

        // Update selection extent to include newly visible area
        if let document = gridView?.document,
           let anchor = document.selection.anchor {
            let mouseLocation = window?.mouseLocationOutsideOfEventStream ?? .zero
            let localLocation = convert(mouseLocation, from: nil)
            if let newExtent = addressAt(point: localLocation) {
                document.selection.extent = newExtent
                needsDisplay = true
            }
        }
    }

    private func checkAutoscroll(at location: CGPoint) {
        guard let scrollView = enclosingScrollView else { return }

        let visibleBounds = scrollView.contentView.bounds
        var dx: CGFloat = 0
        var dy: CGFloat = 0

        // Check horizontal edges (beyond row header)
        let leftEdge = visibleBounds.minX + rowHeaderWidth
        let rightEdge = visibleBounds.maxX

        if location.x > rightEdge - autoscrollEdgeInset {
            dx = autoscrollSpeed
        } else if location.x < leftEdge + autoscrollEdgeInset && location.x > leftEdge {
            dx = -autoscrollSpeed
        }

        // Check vertical edges (beyond column header)
        let topEdge = visibleBounds.minY + headerHeight
        let bottomEdge = visibleBounds.maxY

        if location.y > bottomEdge - autoscrollEdgeInset {
            dy = autoscrollSpeed
        } else if location.y < topEdge + autoscrollEdgeInset && location.y > topEdge {
            dy = -autoscrollSpeed
        }

        if dx != 0 || dy != 0 {
            startAutoscroll(dx: dx, dy: dy)
        } else {
            stopAutoscroll()
        }
    }

    public override func mouseDragged(with event: NSEvent) {
        // Handle column resize drag
        if isResizingColumn {
            handleColumnResize(event: event)
            return
        }

        // Handle row resize drag
        if isResizingRow {
            handleRowResize(event: event)
            return
        }

        // Handle fill drag
        if isFillDragging, let sourceRange = fillSourceRange {
            let location = convert(event.locationInWindow, from: nil)
            let currentAddress = addressAt(point: location) ?? sourceRange.end

            // Determine fill direction based on drag position
            let deltaCol = currentAddress.column - sourceRange.end.column
            let deltaRow = currentAddress.row - sourceRange.end.row

            if abs(deltaRow) > abs(deltaCol) && deltaRow > 0 {
                fillDragDirection = .down
                fillPreviewEndAddress = CellAddress(column: sourceRange.end.column, row: currentAddress.row)
            } else if abs(deltaCol) > abs(deltaRow) && deltaCol > 0 {
                fillDragDirection = .right
                fillPreviewEndAddress = CellAddress(column: currentAddress.column, row: sourceRange.end.row)
            } else {
                fillDragDirection = .none
                fillPreviewEndAddress = nil
            }

            needsDisplay = true
            return
        }

        let location = convert(event.locationInWindow, from: nil)
        let hitArea = hitTest(point: location)

        // Check for column header dragging (reorder)
        if let startCol = dragStartColumn {
            if case .columnHeader(let currentCol) = hitArea, currentCol != startCol {
                isDraggingColumn = true
                gridView?.showColumnDragIndicator(from: startCol, to: currentCol)
            }
            return
        }

        // Handle cell range dragging
        if case .cell(let address) = hitArea {
            // If editing a formula, extend the range reference
            if let gridView = gridView, gridView.isEditingFormula {
                gridView.extendCellReference(to: address)
                checkAutoscroll(at: location)
                return
            }

            gridView?.document?.selection.extent = address
            checkAutoscroll(at: location)
            needsDisplay = true
        }

        // Handle column selection dragging
        if case .columnHeader(let col) = hitArea {
            if let anchor = selectionAnchorColumn {
                let minCol = min(anchor, col)
                let maxCol = max(anchor, col)
                gridView?.document?.selection = CellSelection.columns(minCol...maxCol)
                checkAutoscroll(at: location)
                needsDisplay = true
            }
        }

        // Handle row selection dragging
        if case .rowHeader(let row) = hitArea {
            if let anchor = selectionAnchorRow {
                let minRow = min(anchor, row)
                let maxRow = max(anchor, row)
                gridView?.document?.selection = CellSelection.rows(minRow...maxRow)
                checkAutoscroll(at: location)
                needsDisplay = true
            }
        }
    }

    public override func mouseUp(with event: NSEvent) {
        // Stop autoscroll timer
        stopAutoscroll()

        // Reset resize state
        if isResizingColumn || isResizingRow {
            isResizingColumn = false
            isResizingRow = false
            resizeColumnIndex = -1
            resizeRowIndex = -1
            NSCursor.arrow.set()
            return
        }

        // Handle fill drag completion
        if isFillDragging, let sourceRange = fillSourceRange,
           let endAddress = fillPreviewEndAddress,
           fillDragDirection != .none {
            performFill(from: sourceRange, to: endAddress, direction: fillDragDirection)

            isFillDragging = false
            fillSourceRange = nil
            fillPreviewEndAddress = nil
            fillDragDirection = .none
            needsDisplay = true
            return
        }

        // Reset fill state if no valid fill
        isFillDragging = false
        fillSourceRange = nil
        fillPreviewEndAddress = nil
        fillDragDirection = .none

        if isDraggingColumn, let startCol = dragStartColumn {
            let location = convert(event.locationInWindow, from: nil)
            let hitArea = hitTest(point: location)

            if case .columnHeader(let targetCol) = hitArea, targetCol != startCol {
                gridView?.reorderColumn(from: startCol, to: targetCol)
            }

            gridView?.hideColumnDragIndicator()
        }

        isDraggingColumn = false
        dragStartColumn = nil
    }

    // MARK: - Right-Click Context Menu

    public override func rightMouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let hitArea = hitTest(point: location)

        switch hitArea {
        case .columnHeader(let col):
            showColumnContextMenu(for: col, at: location, event: event)
        case .rowHeader(let row):
            showRowContextMenu(for: row, at: location, event: event)
        default:
            super.rightMouseDown(with: event)
        }
    }

    private func showColumnContextMenu(for column: Int, at location: CGPoint, event: NSEvent) {
        guard let sheet = gridView?.document?.activeSheet else { return }

        let menu = NSMenu()

        // Insert column
        let insertItem = NSMenuItem(title: "Insert Column Left", action: #selector(insertColumnLeft(_:)), keyEquivalent: "")
        insertItem.target = self
        insertItem.representedObject = column
        menu.addItem(insertItem)

        // Delete column
        let deleteItem = NSMenuItem(title: "Delete Column", action: #selector(deleteColumn(_:)), keyEquivalent: "")
        deleteItem.target = self
        deleteItem.representedObject = column
        menu.addItem(deleteItem)

        menu.addItem(NSMenuItem.separator())

        // Hide column
        let hideItem = NSMenuItem(title: "Hide Column", action: #selector(hideColumn(_:)), keyEquivalent: "")
        hideItem.target = self
        hideItem.representedObject = column
        menu.addItem(hideItem)

        // Unhide adjacent columns
        let adjacentHidden = sheet.hiddenColumnsAdjacentTo(column)
        if !adjacentHidden.isEmpty {
            let unhideItem = NSMenuItem(title: "Unhide Adjacent Columns", action: #selector(unhideAdjacentColumns(_:)), keyEquivalent: "")
            unhideItem.target = self
            unhideItem.representedObject = adjacentHidden
            menu.addItem(unhideItem)
        }

        // Unhide all columns
        if !sheet.hiddenColumns.isEmpty {
            let unhideAllItem = NSMenuItem(title: "Unhide All Columns", action: #selector(unhideAllColumns(_:)), keyEquivalent: "")
            unhideAllItem.target = self
            menu.addItem(unhideAllItem)
        }

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func showRowContextMenu(for row: Int, at location: CGPoint, event: NSEvent) {
        guard let sheet = gridView?.document?.activeSheet else { return }

        let menu = NSMenu()

        // Insert row
        let insertItem = NSMenuItem(title: "Insert Row Above", action: #selector(insertRowAbove(_:)), keyEquivalent: "")
        insertItem.target = self
        insertItem.representedObject = row
        menu.addItem(insertItem)

        // Delete row
        let deleteItem = NSMenuItem(title: "Delete Row", action: #selector(deleteRow(_:)), keyEquivalent: "")
        deleteItem.target = self
        deleteItem.representedObject = row
        menu.addItem(deleteItem)

        menu.addItem(NSMenuItem.separator())

        // Hide row
        let hideItem = NSMenuItem(title: "Hide Row", action: #selector(hideRow(_:)), keyEquivalent: "")
        hideItem.target = self
        hideItem.representedObject = row
        menu.addItem(hideItem)

        // Unhide adjacent rows
        let adjacentHidden = sheet.hiddenRowsAdjacentTo(row)
        if !adjacentHidden.isEmpty {
            let unhideItem = NSMenuItem(title: "Unhide Adjacent Rows", action: #selector(unhideAdjacentRows(_:)), keyEquivalent: "")
            unhideItem.target = self
            unhideItem.representedObject = adjacentHidden
            menu.addItem(unhideItem)
        }

        // Unhide all rows
        if !sheet.hiddenRows.isEmpty {
            let unhideAllItem = NSMenuItem(title: "Unhide All Rows", action: #selector(unhideAllRows(_:)), keyEquivalent: "")
            unhideAllItem.target = self
            menu.addItem(unhideAllItem)
        }

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    // MARK: - Context Menu Actions

    @objc private func insertColumnLeft(_ sender: NSMenuItem) {
        guard let column = sender.representedObject as? Int,
              let document = gridView?.document else { return }
        let op = InsertColumnsOp(sheetIndex: document.activeSheetIndex, startColumn: column, count: 1)
        try? document.opHistory.execute(op, on: document.workbook)
        document.recalculate()
        document.objectWillChange.send()
        gridView?.reloadData()
    }

    @objc private func deleteColumn(_ sender: NSMenuItem) {
        guard let column = sender.representedObject as? Int,
              let document = gridView?.document else { return }
        let op = DeleteColumnsOp.capturing(sheetIndex: document.activeSheetIndex, startColumn: column, count: 1, from: document.workbook)
        try? document.opHistory.execute(op, on: document.workbook)
        document.recalculate()
        document.objectWillChange.send()
        gridView?.reloadData()
    }

    @objc private func hideColumn(_ sender: NSMenuItem) {
        guard let column = sender.representedObject as? Int,
              let sheet = gridView?.document?.activeSheet else { return }
        sheet.hideColumn(column)
        gridView?.reloadData()
    }

    @objc private func unhideAdjacentColumns(_ sender: NSMenuItem) {
        guard let columns = sender.representedObject as? [Int],
              let sheet = gridView?.document?.activeSheet else { return }
        for col in columns {
            sheet.unhideColumn(col)
        }
        gridView?.reloadData()
    }

    @objc private func unhideAllColumns(_ sender: NSMenuItem) {
        guard let sheet = gridView?.document?.activeSheet else { return }
        sheet.hiddenColumns.removeAll()
        gridView?.reloadData()
    }

    @objc private func insertRowAbove(_ sender: NSMenuItem) {
        guard let row = sender.representedObject as? Int,
              let document = gridView?.document else { return }
        let op = InsertRowsOp(sheetIndex: document.activeSheetIndex, startRow: row, count: 1)
        try? document.opHistory.execute(op, on: document.workbook)
        document.recalculate()
        document.objectWillChange.send()
        gridView?.reloadData()
    }

    @objc private func deleteRow(_ sender: NSMenuItem) {
        guard let row = sender.representedObject as? Int,
              let document = gridView?.document else { return }
        let op = DeleteRowsOp.capturing(sheetIndex: document.activeSheetIndex, startRow: row, count: 1, from: document.workbook)
        try? document.opHistory.execute(op, on: document.workbook)
        document.recalculate()
        document.objectWillChange.send()
        gridView?.reloadData()
    }

    @objc private func hideRow(_ sender: NSMenuItem) {
        guard let row = sender.representedObject as? Int,
              let sheet = gridView?.document?.activeSheet else { return }
        sheet.hideRow(row)
        gridView?.reloadData()
    }

    @objc private func unhideAdjacentRows(_ sender: NSMenuItem) {
        guard let rows = sender.representedObject as? [Int],
              let sheet = gridView?.document?.activeSheet else { return }
        for row in rows {
            sheet.unhideRow(row)
        }
        gridView?.reloadData()
    }

    @objc private func unhideAllRows(_ sender: NSMenuItem) {
        guard let sheet = gridView?.document?.activeSheet else { return }
        sheet.hiddenRows.removeAll()
        gridView?.reloadData()
    }

    // MARK: - Fill Operations

    private func performFill(from sourceRange: RangeAddress, to endAddress: CellAddress, direction: FillDirection) {
        guard let document = gridView?.document,
              let sheet = document.activeSheet else { return }

        switch direction {
        case .down:
            // Fill down: copy each column's cells downward
            for col in sourceRange.start.column...sourceRange.end.column {
                // Get source values
                var sourceValues: [String] = []
                for row in sourceRange.start.row...sourceRange.end.row {
                    sourceValues.append(sheet.cell(at: CellAddress(column: col, row: row)))
                }

                // Detect numeric series
                let series = detectSeries(values: sourceValues)

                // Fill down to endAddress.row
                let targetRowCount = endAddress.row - sourceRange.end.row
                for offset in 1...targetRowCount {
                    let targetRow = sourceRange.end.row + offset
                    let sourceIdx = (offset - 1) % sourceValues.count
                    let value: String

                    if let increment = series {
                        // Continue numeric series
                        let baseValue = Double(sourceValues.last ?? "0") ?? 0
                        let newValue = baseValue + increment * Double(offset)
                        if newValue == newValue.rounded() {
                            value = String(Int(newValue))
                        } else {
                            value = String(newValue)
                        }
                    } else if sourceValues[sourceIdx].hasPrefix("=") {
                        // Adjust formula references
                        let rowDelta = targetRow - (sourceRange.start.row + sourceIdx)
                        value = adjustFormulaReferences(sourceValues[sourceIdx], rowDelta: rowDelta, colDelta: 0)
                    } else {
                        // Copy as-is
                        value = sourceValues[sourceIdx]
                    }

                    document.setCell(at: CellAddress(column: col, row: targetRow), value: value)
                }
            }

        case .right:
            // Fill right: copy each row's cells rightward
            for row in sourceRange.start.row...sourceRange.end.row {
                // Get source values
                var sourceValues: [String] = []
                for col in sourceRange.start.column...sourceRange.end.column {
                    sourceValues.append(sheet.cell(at: CellAddress(column: col, row: row)))
                }

                // Detect numeric series
                let series = detectSeries(values: sourceValues)

                // Fill right to endAddress.column
                let targetColCount = endAddress.column - sourceRange.end.column
                for offset in 1...targetColCount {
                    let targetCol = sourceRange.end.column + offset
                    let sourceIdx = (offset - 1) % sourceValues.count
                    let value: String

                    if let increment = series {
                        // Continue numeric series
                        let baseValue = Double(sourceValues.last ?? "0") ?? 0
                        let newValue = baseValue + increment * Double(offset)
                        if newValue == newValue.rounded() {
                            value = String(Int(newValue))
                        } else {
                            value = String(newValue)
                        }
                    } else if sourceValues[sourceIdx].hasPrefix("=") {
                        // Adjust formula references
                        let colDelta = targetCol - (sourceRange.start.column + sourceIdx)
                        value = adjustFormulaReferences(sourceValues[sourceIdx], rowDelta: 0, colDelta: colDelta)
                    } else {
                        // Copy as-is
                        value = sourceValues[sourceIdx]
                    }

                    document.setCell(at: CellAddress(column: targetCol, row: row), value: value)
                }
            }

        case .none:
            break
        }

        // Update selection to include filled range
        let newExtent: CellAddress
        switch direction {
        case .down:
            newExtent = CellAddress(column: sourceRange.end.column, row: endAddress.row)
        case .right:
            newExtent = CellAddress(column: endAddress.column, row: sourceRange.end.row)
        case .none:
            newExtent = sourceRange.end
        }

        document.selection = CellSelection(anchor: sourceRange.start, extent: newExtent)
        document.objectWillChange.send()
        gridView?.reloadData()
    }

    /// Detect numeric series from values. Returns increment if series detected, nil otherwise.
    private func detectSeries(values: [String]) -> Double? {
        guard values.count >= 2 else { return nil }

        // Try to parse all values as numbers
        var numbers: [Double] = []
        for value in values {
            guard let num = Double(value) else { return nil }
            numbers.append(num)
        }

        // Check for constant increment
        let increments = zip(numbers.dropFirst(), numbers).map { $0 - $1 }
        guard let first = increments.first else { return nil }

        // All increments should be the same (within tolerance)
        let allSame = increments.allSatisfy { abs($0 - first) < 0.0001 }
        return allSame ? first : nil
    }

    private func addressAt(point: CGPoint) -> CellAddress? {
        guard point.x >= rowHeaderWidth, point.y >= headerHeight else { return nil }
        let col = columnAt(x: point.x)
        let row = rowAt(y: point.y)
        return CellAddress(column: col, row: row)
    }

    func cellRect(for address: CellAddress) -> CGRect {
        let x = columnStartX(at: address.column)
        let y = rowStartY(at: address.row)
        let width = columnWidth(at: address.column)
        let height = rowHeight(at: address.row)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - Column/Row Resize Mouse Handling

    public override func resetCursorRects() {
        super.resetCursorRects()
        // This is called when the cursor needs to be updated
    }

    public override func mouseMoved(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)

        // Check if we're in the column header area
        if location.y >= visibleRect.minY && location.y < visibleRect.minY + headerHeight {
            if let _ = isNearColumnEdge(x: location.x) {
                NSCursor.resizeLeftRight.set()
                toolTip = nil
                return
            }
        }

        // Check if we're in the row header area
        if location.x >= visibleRect.minX && location.x < visibleRect.minX + rowHeaderWidth {
            if let _ = isNearRowEdge(y: location.y) {
                NSCursor.resizeUpDown.set()
                toolTip = nil
                return
            }
        }

        // Check for error cell and show tooltip
        if let address = addressAt(point: location),
           let document = gridView?.document {
            let displayValue = document.getDisplayValue(at: address)
            if displayValue.hasPrefix("#") {
                // This is an error - show tooltip with explanation
                let errorTooltip = getErrorExplanation(for: displayValue)
                toolTip = errorTooltip
            } else {
                toolTip = nil
            }
        } else {
            toolTip = nil
        }

        NSCursor.arrow.set()
    }

    /// Get human-readable explanation for error codes
    private func getErrorExplanation(for error: String) -> String {
        switch error {
        case "#DIV/0!":
            return "Division by zero: The formula is trying to divide by zero or an empty cell."
        case "#VALUE!":
            return "Value error: The value used in the formula is of the wrong type."
        case "#REF!":
            return "Reference error: The cell reference is not valid (may have been deleted)."
        case "#NAME?":
            return "Name error: The formula contains an unrecognized function or name."
        case "#N/A":
            return "Not available: The requested value could not be found."
        case "#CIRCULAR!":
            return "Circular reference: The formula refers to itself, creating a loop."
        default:
            return "Error: \(error)"
        }
    }

    func handleColumnResize(event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let delta = location.x - resizeStartX

        if let sheet = gridView?.document?.activeSheet {
            let newWidth = max(20, resizeOriginalSize + delta)
            sheet.setColumnWidth(at: resizeColumnIndex, width: Double(newWidth))
            gridView?.reloadData()
        }
    }

    func handleRowResize(event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let delta = location.y - resizeStartY

        if let sheet = gridView?.document?.activeSheet {
            let newHeight = max(12, resizeOriginalSize + delta)
            sheet.setRowHeight(at: resizeRowIndex, height: Double(newHeight))
            gridView?.reloadData()
        }
    }

    func autoFitColumn(at index: Int) {
        guard let document = gridView?.document,
              let sheet = document.activeSheet else { return }

        var maxWidth: CGFloat = 40  // Minimum width

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        ]

        let rowCount = max(sheet.rowCount, 100)
        for row in 0..<min(rowCount, 1000) {  // Limit to first 1000 rows for performance
            let address = CellAddress(column: index, row: row)
            let value = document.getDisplayValue(at: address)
            if !value.isEmpty {
                let size = (value as NSString).size(withAttributes: attrs)
                maxWidth = max(maxWidth, size.width + 12)  // Add padding
            }
        }

        sheet.setColumnWidth(at: index, width: Double(min(maxWidth, 500)))
        gridView?.reloadData()
    }

    func autoFitRow(at index: Int) {
        guard let sheet = gridView?.document?.activeSheet else { return }

        // For rows, we use a simpler approach - just ensure content fits
        let defaultHeight = RowMeta.defaultHeight
        sheet.setRowHeight(at: index, height: defaultHeight)
        gridView?.reloadData()
    }
}

/// NSView-based spreadsheet grid with virtualized rendering
public class SpreadsheetGridView: NSView {
    public weak var document: SpreadsheetDocument?

    // Fixed header sizes
    private let headerHeight: CGFloat = 24
    private let rowHeaderWidth: CGFloat = 50

    // Default cell sizes (for calculations when sheet not available)
    private let defaultCellWidth: CGFloat = 100
    private let defaultCellHeight: CGFloat = 24

    private var editingTextField: CellTextField?
    var editingAddress: CellAddress?
    private var originalValue: String = ""

    // For formula cell reference insertion
    var isEditingFormula: Bool {
        guard let text = editingTextField?.stringValue else { return false }
        return text.hasPrefix("=")
    }
    var formulaReferenceStart: CellAddress?

    // Formula reference highlighting
    var currentFormulaReferences: [FormulaReference] = []
    var activeReferenceIndex: Int = -1  // Index of reference where caret is positioned

    /// Update formula references based on current text and caret position
    func updateFormulaReferences() {
        guard let textField = editingTextField else {
            currentFormulaReferences = []
            activeReferenceIndex = -1
            return
        }

        let text = textField.stringValue
        guard text.hasPrefix("=") else {
            currentFormulaReferences = []
            activeReferenceIndex = -1
            return
        }

        // Extract references from formula (skip the leading =)
        let formula = String(text.dropFirst())
        currentFormulaReferences = extractFormulaReferences(from: formula)

        // Adjust text ranges to account for the leading =
        currentFormulaReferences = currentFormulaReferences.map { ref in
            FormulaReference(
                range: ref.range,
                textRange: NSRange(location: ref.textRange.location + 1, length: ref.textRange.length),
                colorIndex: ref.colorIndex,
                sheetName: ref.sheetName
            )
        }

        // Find which reference the caret is in (if any)
        activeReferenceIndex = -1
        if let editor = textField.currentEditor() {
            let caretPos = editor.selectedRange.location
            for (i, ref) in currentFormulaReferences.enumerated() {
                if caretPos >= ref.textRange.location && caretPos <= ref.textRange.location + ref.textRange.length {
                    activeReferenceIndex = i
                    break
                }
            }
        }

        contentView.needsDisplay = true
    }

    private let scrollView: NSScrollView
    let contentView: GridContentView

    public override init(frame frameRect: NSRect) {
        scrollView = NSScrollView(frame: frameRect)
        contentView = GridContentView(frame: frameRect)
        super.init(frame: frameRect)
        setupViews()
    }

    required init?(coder: NSCoder) {
        scrollView = NSScrollView()
        contentView = GridContentView()
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .white

        contentView.gridView = self
        scrollView.documentView = contentView

        addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    public func reloadData() {
        guard let sheet = document?.activeSheet else { return }

        let cols = max(sheet.columnCount, 26)
        let rows = max(sheet.rowCount, 100)

        // Calculate content size using dynamic widths/heights
        var contentWidth = rowHeaderWidth
        for col in 0..<cols {
            contentWidth += CGFloat(sheet.columnWidth(at: col))
        }

        var contentHeight = headerHeight
        for row in 0..<rows {
            contentHeight += CGFloat(sheet.rowHeight(at: row))
        }

        contentView.frame = NSRect(x: 0, y: 0, width: contentWidth, height: contentHeight)
        contentView.needsDisplay = true
    }

    // MARK: - Keyboard Handling

    public override var acceptsFirstResponder: Bool { true }

    public override func keyDown(with event: NSEvent) {
        guard let document = document,
              let anchor = document.selection.anchor else {
            super.keyDown(with: event)
            return
        }

        let isShift = event.modifierFlags.contains(.shift)
        let isCmd = event.modifierFlags.contains(.command)
        let extent = document.selection.extent ?? anchor

        switch event.keyCode {
        case 36: // Return - start editing existing content (or move down if not editing)
            if !isShift {
                startEditing(at: anchor, clearContent: false)
            } else {
                // Shift+Enter: move up (outside edit mode)
                let newRow = max(0, anchor.row - 1)
                let newAddress = CellAddress(column: anchor.column, row: newRow)
                document.selection = CellSelection(anchor: newAddress)
                scrollToSelection()
            }
        case 48: // Tab - move right (Shift+Tab: move left)
            if isShift {
                let newCol = max(0, anchor.column - 1)
                let newAddress = CellAddress(column: newCol, row: anchor.row)
                document.selection = CellSelection(anchor: newAddress)
            } else {
                let newAddress = CellAddress(column: anchor.column + 1, row: anchor.row)
                document.selection = CellSelection(anchor: newAddress)
            }
            scrollToSelection()
            contentView.needsDisplay = true
        case 51: // Delete/Backspace - clear selection
            clearSelection()
            contentView.needsDisplay = true
        case 53: // Escape
            break
        case 115: // Home
            handleHomeKey(anchor: anchor, isCmd: isCmd, isShift: isShift)
        case 119: // End
            handleEndKey(anchor: anchor, isCmd: isCmd, isShift: isShift)
        case 116: // Page Up
            handlePageUp(anchor: anchor, isShift: isShift)
        case 121: // Page Down
            handlePageDown(anchor: anchor, isShift: isShift)
        case 120: // F2 - start editing
            startEditing(at: anchor, clearContent: false)
        case 123: // Left Arrow
            handleArrowKey(direction: .left, anchor: anchor, extent: extent, isShift: isShift, isCmd: isCmd)
        case 124: // Right Arrow
            handleArrowKey(direction: .right, anchor: anchor, extent: extent, isShift: isShift, isCmd: isCmd)
        case 125: // Down Arrow
            handleArrowKey(direction: .down, anchor: anchor, extent: extent, isShift: isShift, isCmd: isCmd)
        case 126: // Up Arrow
            handleArrowKey(direction: .up, anchor: anchor, extent: extent, isShift: isShift, isCmd: isCmd)
        default:
            // Any printable character - start editing and type
            if let chars = event.characters, !chars.isEmpty {
                let char = chars.first!
                if char.isPrintableCharacter {
                    startEditing(at: anchor, clearContent: true, initialChar: chars)
                    return
                }
            }
            super.keyDown(with: event)
        }
    }

    // MARK: - Navigation Helpers

    private enum ArrowDirection {
        case up, down, left, right
    }

    private func handleArrowKey(direction: ArrowDirection, anchor: CellAddress, extent: CellAddress, isShift: Bool, isCmd: Bool) {
        guard let document = document else { return }

        let targetAddress: CellAddress
        if isCmd {
            // Jump to data edge
            targetAddress = jumpToEdge(from: isShift ? extent : anchor, direction: direction)
        } else {
            // Move one cell
            targetAddress = moveOneCell(from: isShift ? extent : anchor, direction: direction)
        }

        if isShift {
            // Extend selection
            document.selection.extent = targetAddress
        } else {
            // Move selection
            document.selection = CellSelection(anchor: targetAddress)
        }

        scrollToSelection()
        contentView.needsDisplay = true
    }

    private func moveOneCell(from address: CellAddress, direction: ArrowDirection) -> CellAddress {
        switch direction {
        case .up:
            return CellAddress(column: address.column, row: max(0, address.row - 1))
        case .down:
            return CellAddress(column: address.column, row: address.row + 1)
        case .left:
            return CellAddress(column: max(0, address.column - 1), row: address.row)
        case .right:
            return CellAddress(column: address.column + 1, row: address.row)
        }
    }

    private func jumpToEdge(from address: CellAddress, direction: ArrowDirection) -> CellAddress {
        guard let sheet = document?.activeSheet else { return address }

        var current = address
        let maxRow = max(sheet.rowCount - 1, 0)
        let maxCol = max(sheet.columnCount - 1, 0)

        // Check if current cell is empty
        let currentIsEmpty = sheet.cell(at: current).isEmpty

        switch direction {
        case .up:
            if current.row == 0 { return current }
            if currentIsEmpty {
                // Find first non-empty cell going up
                for row in stride(from: current.row - 1, through: 0, by: -1) {
                    if !sheet.cell(at: CellAddress(column: current.column, row: row)).isEmpty {
                        return CellAddress(column: current.column, row: row)
                    }
                }
                return CellAddress(column: current.column, row: 0)
            } else {
                // Find edge of data region
                for row in stride(from: current.row - 1, through: 0, by: -1) {
                    if sheet.cell(at: CellAddress(column: current.column, row: row)).isEmpty {
                        return CellAddress(column: current.column, row: row + 1)
                    }
                }
                return CellAddress(column: current.column, row: 0)
            }

        case .down:
            if currentIsEmpty {
                // Find first non-empty cell going down
                for row in (current.row + 1)...max(maxRow, current.row + 100) {
                    if row < sheet.rowCount && !sheet.cell(at: CellAddress(column: current.column, row: row)).isEmpty {
                        return CellAddress(column: current.column, row: row)
                    }
                }
                return CellAddress(column: current.column, row: maxRow)
            } else {
                // Find edge of data region
                for row in (current.row + 1)...max(maxRow, current.row + 100) {
                    if row >= sheet.rowCount || sheet.cell(at: CellAddress(column: current.column, row: row)).isEmpty {
                        return CellAddress(column: current.column, row: row - 1)
                    }
                }
                return CellAddress(column: current.column, row: maxRow)
            }

        case .left:
            if current.column == 0 { return current }
            if currentIsEmpty {
                // Find first non-empty cell going left
                for col in stride(from: current.column - 1, through: 0, by: -1) {
                    if !sheet.cell(at: CellAddress(column: col, row: current.row)).isEmpty {
                        return CellAddress(column: col, row: current.row)
                    }
                }
                return CellAddress(column: 0, row: current.row)
            } else {
                // Find edge of data region
                for col in stride(from: current.column - 1, through: 0, by: -1) {
                    if sheet.cell(at: CellAddress(column: col, row: current.row)).isEmpty {
                        return CellAddress(column: col + 1, row: current.row)
                    }
                }
                return CellAddress(column: 0, row: current.row)
            }

        case .right:
            if currentIsEmpty {
                // Find first non-empty cell going right
                for col in (current.column + 1)...max(maxCol, current.column + 100) {
                    if col < sheet.columnCount && !sheet.cell(at: CellAddress(column: col, row: current.row)).isEmpty {
                        return CellAddress(column: col, row: current.row)
                    }
                }
                return CellAddress(column: maxCol, row: current.row)
            } else {
                // Find edge of data region
                for col in (current.column + 1)...max(maxCol, current.column + 100) {
                    if col >= sheet.columnCount || sheet.cell(at: CellAddress(column: col, row: current.row)).isEmpty {
                        return CellAddress(column: col - 1, row: current.row)
                    }
                }
                return CellAddress(column: maxCol, row: current.row)
            }
        }
    }

    private func handleHomeKey(anchor: CellAddress, isCmd: Bool, isShift: Bool) {
        guard let document = document else { return }

        let targetAddress: CellAddress
        if isCmd {
            // Cmd+Home: go to A1
            targetAddress = CellAddress(column: 0, row: 0)
        } else {
            // Home: go to column A of current row
            targetAddress = CellAddress(column: 0, row: anchor.row)
        }

        if isShift {
            document.selection.extent = targetAddress
        } else {
            document.selection = CellSelection(anchor: targetAddress)
        }
        scrollToSelection()
        contentView.needsDisplay = true
    }

    private func handleEndKey(anchor: CellAddress, isCmd: Bool, isShift: Bool) {
        guard let document = document,
              let sheet = document.activeSheet else { return }

        let targetAddress: CellAddress
        if isCmd {
            // Cmd+End: go to last cell with data
            var lastRow = 0
            var lastCol = 0
            for (rowIdx, row) in sheet.cells.enumerated() {
                for (colIdx, cell) in row.enumerated() {
                    if !cell.isEmpty {
                        lastRow = max(lastRow, rowIdx)
                        lastCol = max(lastCol, colIdx)
                    }
                }
            }
            targetAddress = CellAddress(column: lastCol, row: lastRow)
        } else {
            // End: go to last column with data in current row
            var lastCol = 0
            if anchor.row < sheet.cells.count {
                for (colIdx, cell) in sheet.cells[anchor.row].enumerated() {
                    if !cell.isEmpty {
                        lastCol = colIdx
                    }
                }
            }
            targetAddress = CellAddress(column: lastCol, row: anchor.row)
        }

        if isShift {
            document.selection.extent = targetAddress
        } else {
            document.selection = CellSelection(anchor: targetAddress)
        }
        scrollToSelection()
        contentView.needsDisplay = true
    }

    private func handlePageUp(anchor: CellAddress, isShift: Bool) {
        guard let document = document, let sheet = document.activeSheet else { return }

        // Calculate approximate visible rows using default height
        let visibleHeight = scrollView.contentView.bounds.height
        var rowsToMove = 0
        var heightSum: CGFloat = 0
        while heightSum < visibleHeight && rowsToMove < 100 {
            heightSum += CGFloat(sheet.rowHeight(at: anchor.row - rowsToMove))
            rowsToMove += 1
        }
        rowsToMove = max(1, rowsToMove - 1)

        let newRow = max(0, anchor.row - rowsToMove)
        let targetAddress = CellAddress(column: anchor.column, row: newRow)

        if isShift {
            document.selection.extent = targetAddress
        } else {
            document.selection = CellSelection(anchor: targetAddress)
        }
        scrollToSelection()
        contentView.needsDisplay = true
    }

    private func handlePageDown(anchor: CellAddress, isShift: Bool) {
        guard let document = document, let sheet = document.activeSheet else { return }

        // Calculate approximate visible rows using default height
        let visibleHeight = scrollView.contentView.bounds.height
        var rowsToMove = 0
        var heightSum: CGFloat = 0
        while heightSum < visibleHeight && rowsToMove < 100 {
            heightSum += CGFloat(sheet.rowHeight(at: anchor.row + rowsToMove))
            rowsToMove += 1
        }
        rowsToMove = max(1, rowsToMove - 1)

        let newRow = anchor.row + rowsToMove
        let targetAddress = CellAddress(column: anchor.column, row: newRow)

        if isShift {
            document.selection.extent = targetAddress
        } else {
            document.selection = CellSelection(anchor: targetAddress)
        }
        scrollToSelection()
        contentView.needsDisplay = true
    }

    private func scrollToSelection() {
        guard let anchor = document?.selection.anchor else { return }
        let extent = document?.selection.extent ?? anchor

        // Scroll to make the active cell (extent if extending, anchor otherwise) visible
        let activeCell = document?.selection.extent != nil ? extent : anchor
        let cellRect = contentView.cellRect(for: activeCell)
        contentView.scrollToVisible(cellRect)
    }

    private func clearSelection() {
        guard let document = document else { return }

        // Clear all cells in selection
        if let range = document.selection.range {
            var emptyValues: [[String]] = []
            for _ in range.start.row...range.end.row {
                emptyValues.append(Array(repeating: "", count: range.end.column - range.start.column + 1))
            }
            document.setCells(in: range, values: emptyValues)
        } else if let anchor = document.selection.anchor {
            // Fallback: clear single cell
            document.setCell(at: anchor, value: "")
        }
    }

    // MARK: - Editing

    func startEditing(at address: CellAddress, clearContent: Bool, initialChar: String? = nil) {
        guard let sheet = document?.activeSheet else { return }

        // End any existing edit first
        if editingAddress != nil {
            commitEdit()
        }

        let cellRect = contentView.cellRect(for: address)

        // Create custom text field
        let textField = CellTextField(frame: cellRect)
        textField.gridView = self
        originalValue = sheet.cell(at: address)

        if clearContent {
            textField.stringValue = initialChar ?? ""
        } else {
            textField.stringValue = originalValue
        }

        textField.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textField.isBordered = true
        textField.bezelStyle = .squareBezel
        textField.backgroundColor = .white
        textField.focusRingType = .none
        textField.delegate = self

        contentView.addSubview(textField)
        window?.makeFirstResponder(textField)

        // Position cursor at end
        if let editor = textField.currentEditor() {
            editor.moveToEndOfDocument(nil)
        }

        editingTextField = textField
        editingAddress = address
        document?.selection = CellSelection(anchor: address)
        document?.isEditing = true

        // Initialize formula references if editing a formula
        updateFormulaReferences()

        contentView.needsDisplay = true
    }

    func commitEdit() {
        guard let textField = editingTextField, let address = editingAddress else { return }

        let newValue = textField.stringValue

        // Validate formula syntax before committing
        if newValue.hasPrefix("=") {
            let formulaBody = String(newValue.dropFirst())
            let parser = FormulaParser()
            let node = parser.parse(formulaBody)

            // Check if parsing resulted in an error
            if case .error(let error) = node {
                // Show alert and keep editing
                let alert = NSAlert()
                alert.messageText = "Formula Error"
                alert.informativeText = "The formula contains an error: \(error.description)\n\n\(error.explain())"
                alert.alertStyle = .warning
                alert.addButton(withTitle: "Fix Formula")
                alert.addButton(withTitle: "Discard Changes")

                let response = alert.runModal()
                if response == .alertFirstButtonReturn {
                    // User wants to fix - keep editing
                    return
                } else {
                    // User wants to discard - revert to original value
                    textField.stringValue = originalValue
                }
            }
        }

        document?.setCell(at: address, value: newValue)

        textField.removeFromSuperview()
        editingTextField = nil
        editingAddress = nil
        originalValue = ""
        formulaReferenceStart = nil
        currentFormulaReferences = []
        activeReferenceIndex = -1
        document?.isEditing = false

        contentView.needsDisplay = true
        window?.makeFirstResponder(self)
    }

    func commitEditAndMoveDown() {
        guard let address = editingAddress else { return }
        commitEdit()
        let newAddress = CellAddress(column: address.column, row: address.row + 1)
        document?.selection = CellSelection(anchor: newAddress)
        scrollToSelection()
        contentView.needsDisplay = true
    }

    func commitEditAndMoveRight() {
        guard let address = editingAddress else { return }
        commitEdit()
        let newAddress = CellAddress(column: address.column + 1, row: address.row)
        document?.selection = CellSelection(anchor: newAddress)
        scrollToSelection()
        contentView.needsDisplay = true
    }

    func commitEditAndMoveUp() {
        guard let address = editingAddress else { return }
        commitEdit()
        let newRow = max(0, address.row - 1)
        let newAddress = CellAddress(column: address.column, row: newRow)
        document?.selection = CellSelection(anchor: newAddress)
        scrollToSelection()
        contentView.needsDisplay = true
    }

    func commitEditAndMoveLeft() {
        guard let address = editingAddress else { return }
        commitEdit()
        let newCol = max(0, address.column - 1)
        let newAddress = CellAddress(column: newCol, row: address.row)
        document?.selection = CellSelection(anchor: newAddress)
        scrollToSelection()
        contentView.needsDisplay = true
    }

    func cancelEdit() {
        guard let textField = editingTextField else { return }

        textField.removeFromSuperview()
        editingTextField = nil
        editingAddress = nil
        originalValue = ""
        formulaReferenceStart = nil
        currentFormulaReferences = []
        activeReferenceIndex = -1
        document?.isEditing = false

        contentView.needsDisplay = true
        window?.makeFirstResponder(self)
    }

    // MARK: - Column Drag/Reorder

    private var columnDragIndicator: NSView?
    private var dragFromColumn: Int?
    private var dragToColumn: Int?

    func showColumnDragIndicator(from: Int, to: Int) {
        dragFromColumn = from
        dragToColumn = to

        // Create indicator if needed
        if columnDragIndicator == nil {
            let indicator = NSView(frame: .zero)
            indicator.wantsLayer = true
            indicator.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.cgColor
            contentView.addSubview(indicator)
            columnDragIndicator = indicator
        }

        // Position indicator at target column using dynamic widths
        var x = rowHeaderWidth
        for col in 0..<to {
            x += columnWidth(at: col)
        }
        if to > from {
            x += columnWidth(at: to)
        }
        x -= 1
        columnDragIndicator?.frame = CGRect(x: x, y: headerHeight, width: 2, height: contentView.bounds.height - headerHeight)
    }

    private func columnWidth(at index: Int) -> CGFloat {
        guard let sheet = document?.activeSheet else { return defaultCellWidth }
        return CGFloat(sheet.columnWidth(at: index))
    }

    func hideColumnDragIndicator() {
        columnDragIndicator?.removeFromSuperview()
        columnDragIndicator = nil
        dragFromColumn = nil
        dragToColumn = nil
    }

    func reorderColumn(from sourceCol: Int, to targetCol: Int) {
        guard let document = document else { return }

        // Execute the reorder operation
        let op = ReorderColumnsOp.capturing(
            sheetIndex: document.activeSheetIndex,
            fromColumn: sourceCol,
            toColumn: targetCol,
            from: document.workbook
        )
        try? document.opHistory.execute(op, on: document.workbook)
        document.recalculate()
        document.objectWillChange.send()
        reloadData()
    }

    // MARK: - Formula Cell Reference Insertion

    func insertCellReference(_ address: CellAddress) {
        guard let textField = editingTextField else { return }

        formulaReferenceStart = address

        // Get current cursor position and insert reference
        if let editor = textField.currentEditor() as? NSTextView {
            let ref = address.description
            editor.insertText(ref, replacementRange: editor.selectedRange())
        } else {
            textField.stringValue += address.description
        }

        // Update formula references
        updateFormulaReferences()
    }

    func extendCellReference(to address: CellAddress) {
        guard let textField = editingTextField,
              let startAddr = formulaReferenceStart else { return }

        // If dragging to same cell, no range needed
        if startAddr == address {
            return
        }

        // Create range reference
        let rangeRef = RangeAddress(
            start: CellAddress(
                column: min(startAddr.column, address.column),
                row: min(startAddr.row, address.row)
            ),
            end: CellAddress(
                column: max(startAddr.column, address.column),
                row: max(startAddr.row, address.row)
            )
        )

        // Replace the last reference with the range
        if let editor = textField.currentEditor() as? NSTextView {
            let text = editor.string
            // Find and replace the start address with the range
            if let range = text.range(of: startAddr.description, options: .backwards) {
                let nsRange = NSRange(range, in: text)
                editor.replaceCharacters(in: nsRange, with: rangeRef.description)
            }
        }

        // Update formula references
        updateFormulaReferences()
    }
}

extension SpreadsheetGridView: NSTextFieldDelegate {
    public func controlTextDidEndEditing(_ obj: Notification) {
        // Only commit if we're still editing (not already handled by Enter/Tab/Escape)
        if editingTextField != nil {
            commitEdit()
        }
    }

    public func controlTextDidChange(_ obj: Notification) {
        // Update formula references when text changes
        updateFormulaReferences()
    }
}

// Helper extension
extension Character {
    var isPrintableCharacter: Bool {
        // Letters, numbers, and common input characters
        return isLetter || isNumber || self == "=" || self == "+" || self == "-" ||
               self == "*" || self == "/" || self == "." || self == "," ||
               self == "'" || self == "\"" || self == "(" || self == ")" ||
               self == " " || self == "_" || self == "@" || self == "#" ||
               self == "$" || self == "%" || self == "^" || self == "&" ||
               self == "!" || self == "?" || self == "<" || self == ">" ||
               self == "[" || self == "]" || self == "{" || self == "}" ||
               self == ":" || self == ";" || self == "|" || self == "\\" ||
               self == "`" || self == "~"
    }
}

/// SwiftUI wrapper for SpreadsheetGridView
public struct SpreadsheetGridViewRepresentable: NSViewRepresentable {
    @ObservedObject var document: SpreadsheetDocument

    public init(document: SpreadsheetDocument) {
        self.document = document
    }

    public func makeNSView(context: Context) -> SpreadsheetGridView {
        let view = SpreadsheetGridView(frame: .zero)
        view.document = document
        view.reloadData()
        return view
    }

    public func updateNSView(_ nsView: SpreadsheetGridView, context: Context) {
        nsView.document = document
        nsView.reloadData()
    }
}
