import XCTest
@testable import SheetForgeUI
@testable import SheetForgeCore

// MARK: - Cell Selection Tests

final class CellSelectionTests: XCTestCase {

    func testCellSelectionContains() {
        let selection = CellSelection(
            anchor: CellAddress(column: 1, row: 1),
            extent: CellAddress(column: 3, row: 3)
        )

        // Inside selection
        XCTAssertTrue(selection.contains(column: 2, row: 2, totalRows: 100, totalCols: 26))

        // Outside selection
        XCTAssertFalse(selection.contains(column: 0, row: 0, totalRows: 100, totalCols: 26))
        XCTAssertFalse(selection.contains(column: 5, row: 5, totalRows: 100, totalCols: 26))
    }

    func testColumnSelection() {
        let selection = CellSelection.columns(2...4)

        XCTAssertEqual(selection.mode, .columns)
        XCTAssertEqual(selection.selectedColumns, 2...4)

        // Any row in columns 2-4 should be selected
        XCTAssertTrue(selection.contains(column: 2, row: 0, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 3, row: 50, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 4, row: 99, totalRows: 100, totalCols: 26))

        // Other columns should not be selected
        XCTAssertFalse(selection.contains(column: 1, row: 0, totalRows: 100, totalCols: 26))
        XCTAssertFalse(selection.contains(column: 5, row: 0, totalRows: 100, totalCols: 26))

        // Column selection checks
        XCTAssertTrue(selection.isColumnSelected(2))
        XCTAssertTrue(selection.isColumnSelected(3))
        XCTAssertTrue(selection.isColumnSelected(4))
        XCTAssertFalse(selection.isColumnSelected(1))
        XCTAssertFalse(selection.isColumnSelected(5))
    }

    func testRowSelection() {
        let selection = CellSelection.rows(5...10)

        XCTAssertEqual(selection.mode, .rows)
        XCTAssertEqual(selection.selectedRows, 5...10)

        // Any column in rows 5-10 should be selected
        XCTAssertTrue(selection.contains(column: 0, row: 5, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 25, row: 7, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 10, row: 10, totalRows: 100, totalCols: 26))

        // Other rows should not be selected
        XCTAssertFalse(selection.contains(column: 0, row: 4, totalRows: 100, totalCols: 26))
        XCTAssertFalse(selection.contains(column: 0, row: 11, totalRows: 100, totalCols: 26))

        // Row selection checks
        XCTAssertTrue(selection.isRowSelected(5))
        XCTAssertTrue(selection.isRowSelected(7))
        XCTAssertTrue(selection.isRowSelected(10))
        XCTAssertFalse(selection.isRowSelected(4))
        XCTAssertFalse(selection.isRowSelected(11))
    }

    func testEntireSheetSelection() {
        let selection = CellSelection.entireSheet()

        XCTAssertEqual(selection.mode, .entireSheet)

        // All cells should be selected
        XCTAssertTrue(selection.contains(column: 0, row: 0, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 25, row: 99, totalRows: 100, totalCols: 26))
        XCTAssertTrue(selection.contains(column: 13, row: 50, totalRows: 100, totalCols: 26))

        // All columns and rows should show as selected
        XCTAssertTrue(selection.isColumnSelected(0))
        XCTAssertTrue(selection.isColumnSelected(25))
        XCTAssertTrue(selection.isRowSelected(0))
        XCTAssertTrue(selection.isRowSelected(99))
    }

    func testSingleCellIsSingleCell() {
        let selection = CellSelection(anchor: CellAddress(column: 5, row: 10))
        XCTAssertTrue(selection.isSingleCell)

        let selection2 = CellSelection(
            anchor: CellAddress(column: 5, row: 10),
            extent: CellAddress(column: 5, row: 10)
        )
        XCTAssertTrue(selection2.isSingleCell)
    }

    func testRangeSelectionIsNotSingleCell() {
        let selection = CellSelection(
            anchor: CellAddress(column: 1, row: 1),
            extent: CellAddress(column: 3, row: 3)
        )
        XCTAssertFalse(selection.isSingleCell)
    }

    func testColumnSelectionIsNotSingleCell() {
        let selection = CellSelection.columns(2...2)
        XCTAssertFalse(selection.isSingleCell)
    }
}

// MARK: - Formula Reference Extraction Tests

final class FormulaReferenceExtractionTests: XCTestCase {

    func testSimpleCellReference() {
        let refs = extractFormulaReferences(from: "A1")

        XCTAssertEqual(refs.count, 1)
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)
        XCTAssertEqual(refs[0].range.end.column, 0)
        XCTAssertEqual(refs[0].range.end.row, 0)
    }

    func testRangeReference() {
        let refs = extractFormulaReferences(from: "A1:C3")

        XCTAssertEqual(refs.count, 1)
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)
        XCTAssertEqual(refs[0].range.end.column, 2)
        XCTAssertEqual(refs[0].range.end.row, 2)
    }

    func testMultipleReferences() {
        let refs = extractFormulaReferences(from: "A1+B2+C3")

        XCTAssertEqual(refs.count, 3)

        // A1
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)

        // B2
        XCTAssertEqual(refs[1].range.start.column, 1)
        XCTAssertEqual(refs[1].range.start.row, 1)

        // C3
        XCTAssertEqual(refs[2].range.start.column, 2)
        XCTAssertEqual(refs[2].range.start.row, 2)
    }

    func testMixedReferences() {
        let refs = extractFormulaReferences(from: "SUM(A1:B3)+C5")

        XCTAssertEqual(refs.count, 2)

        // A1:B3 range
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)
        XCTAssertEqual(refs[0].range.end.column, 1)
        XCTAssertEqual(refs[0].range.end.row, 2)

        // C5 single cell
        XCTAssertEqual(refs[1].range.start.column, 2)
        XCTAssertEqual(refs[1].range.start.row, 4)
    }

    func testAbsoluteReferences() {
        let refs = extractFormulaReferences(from: "$A$1+$B2+C$3")

        XCTAssertEqual(refs.count, 3)

        // $A$1 -> A1
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)

        // $B2 -> B2
        XCTAssertEqual(refs[1].range.start.column, 1)
        XCTAssertEqual(refs[1].range.start.row, 1)

        // C$3 -> C3
        XCTAssertEqual(refs[2].range.start.column, 2)
        XCTAssertEqual(refs[2].range.start.row, 2)
    }

    func testSheetReference() {
        let refs = extractFormulaReferences(from: "Sheet2!A1")

        XCTAssertEqual(refs.count, 1)
        XCTAssertEqual(refs[0].sheetName, "Sheet2")
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)
    }

    func testColorIndexAssignment() {
        let refs = extractFormulaReferences(from: "A1+B2+C3+D4+E5+F6+G7+H8+I9")

        // Each reference should have a unique color index (cycling through available colors)
        for (i, ref) in refs.enumerated() {
            XCTAssertEqual(ref.colorIndex, i % formulaReferenceColors.count)
        }
    }

    func testEmptyFormula() {
        let refs = extractFormulaReferences(from: "")
        XCTAssertEqual(refs.count, 0)
    }

    func testFormulaWithNoReferences() {
        let refs = extractFormulaReferences(from: "1+2+3")
        XCTAssertEqual(refs.count, 0)
    }

    func testComplexFormula() {
        let refs = extractFormulaReferences(from: "IF(A1>10,SUM(B1:B10),AVERAGE(C1:C10))")

        XCTAssertEqual(refs.count, 3)

        // A1
        XCTAssertEqual(refs[0].range.start.column, 0)
        XCTAssertEqual(refs[0].range.start.row, 0)

        // B1:B10
        XCTAssertEqual(refs[1].range.start.column, 1)
        XCTAssertEqual(refs[1].range.start.row, 0)
        XCTAssertEqual(refs[1].range.end.column, 1)
        XCTAssertEqual(refs[1].range.end.row, 9)

        // C1:C10
        XCTAssertEqual(refs[2].range.start.column, 2)
        XCTAssertEqual(refs[2].range.start.row, 0)
        XCTAssertEqual(refs[2].range.end.column, 2)
        XCTAssertEqual(refs[2].range.end.row, 9)
    }
}
