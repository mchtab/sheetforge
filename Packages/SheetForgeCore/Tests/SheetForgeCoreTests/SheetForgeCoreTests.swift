import XCTest
@testable import SheetForgeCore

final class CellAddressTests: XCTestCase {
    func testA1Parsing() {
        let a1 = CellAddress("A1")
        XCTAssertNotNil(a1)
        XCTAssertEqual(a1?.column, 0)
        XCTAssertEqual(a1?.row, 0)

        let b10 = CellAddress("B10")
        XCTAssertNotNil(b10)
        XCTAssertEqual(b10?.column, 1)
        XCTAssertEqual(b10?.row, 9)

        let aa100 = CellAddress("AA100")
        XCTAssertNotNil(aa100)
        XCTAssertEqual(aa100?.column, 26)
        XCTAssertEqual(aa100?.row, 99)

        let az5 = CellAddress("AZ5")
        XCTAssertNotNil(az5)
        XCTAssertEqual(az5?.column, 51)
        XCTAssertEqual(az5?.row, 4)
    }

    func testA1Description() {
        let addr = CellAddress(column: 0, row: 0)
        XCTAssertEqual(addr.description, "A1")

        let addr2 = CellAddress(column: 26, row: 99)
        XCTAssertEqual(addr2.description, "AA100")

        let addr3 = CellAddress(column: 51, row: 4)
        XCTAssertEqual(addr3.description, "AZ5")
    }

    func testInvalidAddresses() {
        XCTAssertNil(CellAddress(""))
        XCTAssertNil(CellAddress("A"))
        XCTAssertNil(CellAddress("1"))
        XCTAssertNil(CellAddress("A0"))  // Row 0 is invalid in A1 notation
    }
}

final class RangeAddressTests: XCTestCase {
    func testSingleCellRange() {
        let addr = CellAddress("A1")!
        let range = RangeAddress(start: addr)
        XCTAssertEqual(range?.description, "A1")
        XCTAssertEqual(range?.allAddresses.count, 1)
    }

    func testMultiCellRange() {
        let start = CellAddress("A1")!
        let end = CellAddress("C3")!
        let range = RangeAddress(start: start, end: end)
        XCTAssertEqual(range.description, "A1:C3")
        XCTAssertEqual(range.allAddresses.count, 9)  // 3x3 grid
    }

    func testCrossSheetRange() {
        let start = CellAddress("A1")!
        let end = CellAddress("B2")!
        let range = RangeAddress(sheetName: "Sheet2", start: start, end: end)
        XCTAssertEqual(range.description, "Sheet2!A1:B2")
    }
}

final class WorkbookOperationsTests: XCTestCase {
    func testEditCellsOp() throws {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 2, column: 2)

        let range = RangeAddress(
            start: CellAddress(column: 0, row: 0),
            end: CellAddress(column: 1, row: 1)
        )
        let op = EditCellsOp.capturing(sheetIndex: 0, range: range, newValues: [["A", "B"], ["C", "D"]], from: workbook)

        let history = OpHistory()
        try history.execute(op, on: workbook)

        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "A")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "B")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 1)), "C")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 1)), "D")

        // Undo
        _ = try history.undo(on: workbook)
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "")

        // Redo
        _ = try history.redo(on: workbook)
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "A")
    }

    func testInsertDeleteRows() throws {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.cells = [["A1", "B1"], ["A2", "B2"], ["A3", "B3"]]

        let history = OpHistory()

        // Insert 2 rows at index 1
        let insertOp = InsertRowsOp(sheetIndex: 0, startRow: 1, count: 2)
        try history.execute(insertOp, on: workbook)

        XCTAssertEqual(sheet.rowCount, 5)
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "A1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 1)), "")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 3)), "A2")

        // Undo
        _ = try history.undo(on: workbook)
        XCTAssertEqual(sheet.rowCount, 3)
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 1)), "A2")
    }

    func testSheetOperations() throws {
        let workbook = Workbook()
        let history = OpHistory()

        // Add sheet
        let addOp = AddSheetOp(name: "NewSheet")
        try history.execute(addOp, on: workbook)
        XCTAssertEqual(workbook.sheets.count, 2)
        XCTAssertEqual(workbook.sheets[1].name, "NewSheet")

        // Undo add
        _ = try history.undo(on: workbook)
        XCTAssertEqual(workbook.sheets.count, 1)

        // Redo add
        _ = try history.redo(on: workbook)
        XCTAssertEqual(workbook.sheets.count, 2)

        // Rename sheet
        let renameOp = RenameSheetOp(sheetIndex: 1, newName: "Renamed", oldName: "NewSheet")
        try history.execute(renameOp, on: workbook)
        XCTAssertEqual(workbook.sheets[1].name, "Renamed")
    }
}

// MARK: - Formula Engine Tests

final class FormulaParserTests: XCTestCase {
    let parser = FormulaParser()

    func testSimpleNumber() {
        let node = parser.parse("42")
        if case .literal(.number(let n)) = node {
            XCTAssertEqual(n, 42)
        } else {
            XCTFail("Expected number literal")
        }
    }

    func testCellReference() {
        let node = parser.parse("A1")
        if case .cellRef(let addr) = node {
            XCTAssertEqual(addr.column, 0)
            XCTAssertEqual(addr.row, 0)
        } else {
            XCTFail("Expected cell reference")
        }
    }

    func testRangeReference() {
        let node = parser.parse("A1:B2")
        if case .rangeRef(let range) = node {
            XCTAssertEqual(range.start.column, 0)
            XCTAssertEqual(range.start.row, 0)
            XCTAssertEqual(range.end.column, 1)
            XCTAssertEqual(range.end.row, 1)
        } else {
            XCTFail("Expected range reference")
        }
    }

    func testFunctionCall() {
        let node = parser.parse("SUM(A1:A10)")
        if case .functionCall(let name, let args) = node {
            XCTAssertEqual(name, "SUM")
            XCTAssertEqual(args.count, 1)
        } else {
            XCTFail("Expected function call")
        }
    }

    func testBinaryOperation() {
        let node = parser.parse("1+2*3")
        // Should parse as 1 + (2 * 3) due to precedence
        if case .binaryOp(_, let op, _) = node {
            XCTAssertEqual(op, "+")
        } else {
            XCTFail("Expected binary operation")
        }
    }

    func testStringLiteral() {
        let node = parser.parse("\"Hello World\"")
        if case .literal(.text(let s)) = node {
            XCTAssertEqual(s, "Hello World")
        } else {
            XCTFail("Expected text literal")
        }
    }
}

final class CalcEngineTests: XCTestCase {
    func testSimpleFormula() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 2, column: 2)
        sheet.setCell(at: CellAddress(column: 0, row: 0), value: "10")
        sheet.setCell(at: CellAddress(column: 0, row: 1), value: "20")
        sheet.setCell(at: CellAddress(column: 0, row: 2), value: "=A1+A2")

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 0, row: 2)), workbook: workbook)
        if case .number(let n) = result {
            XCTAssertEqual(n, 30)
        } else {
            XCTFail("Expected number result, got \(result)")
        }
    }

    func testSumFunction() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 4, column: 0)
        sheet.setCell(at: CellAddress(column: 0, row: 0), value: "1")
        sheet.setCell(at: CellAddress(column: 0, row: 1), value: "2")
        sheet.setCell(at: CellAddress(column: 0, row: 2), value: "3")
        sheet.setCell(at: CellAddress(column: 0, row: 3), value: "=SUM(A1:A3)")

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 0, row: 3)), workbook: workbook)
        if case .number(let n) = result {
            XCTAssertEqual(n, 6)
        } else {
            XCTFail("Expected number result, got \(result)")
        }
    }

    func testIfFunction() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 1, column: 1)
        sheet.setCell(at: CellAddress(column: 0, row: 0), value: "10")
        sheet.setCell(at: CellAddress(column: 1, row: 0), value: "=IF(A1>5,\"Yes\",\"No\")")

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 1, row: 0)), workbook: workbook)
        if case .text(let s) = result {
            XCTAssertEqual(s, "Yes")
        } else {
            XCTFail("Expected text result, got \(result)")
        }
    }

    func testCircularReference() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 1, column: 1)
        sheet.setCell(at: CellAddress(column: 0, row: 0), value: "=B1")
        sheet.setCell(at: CellAddress(column: 1, row: 0), value: "=A1")

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 0, row: 0)), workbook: workbook)
        if case .error(.circular) = result {
            // Expected
        } else {
            XCTFail("Expected circular error, got \(result)")
        }
    }

    func testDivisionByZero() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.ensureCapacity(row: 0, column: 0)
        sheet.setCell(at: CellAddress(column: 0, row: 0), value: "=1/0")

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 0, row: 0)), workbook: workbook)
        if case .error(.divisionByZero) = result {
            // Expected
        } else {
            XCTFail("Expected division by zero error, got \(result)")
        }
    }

    func testVLookup() {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.cells = [
            ["Apple", "1.50"],
            ["Banana", "0.75"],
            ["Cherry", "2.00"],
            ["=VLOOKUP(\"Banana\",A1:B3,2,FALSE)", ""]
        ]

        let engine = CalcEngine()
        engine.recalculate(workbook)

        let result = engine.getValue(CellKey(sheetIndex: 0, address: CellAddress(column: 0, row: 3)), workbook: workbook)
        if case .number(let n) = result {
            XCTAssertEqual(n, 0.75)
        } else {
            XCTFail("Expected number result, got \(result)")
        }
    }
}

// MARK: - Column Reorder Tests

final class ReorderColumnsTests: XCTestCase {
    func testReorderColumnRight() throws {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.cells = [
            ["A1", "B1", "C1", "D1"],
            ["A2", "B2", "C2", "D2"],
            ["A3", "B3", "C3", "D3"]
        ]
        sheet.columnMetas = [
            ColumnMeta(name: "ColA"),
            ColumnMeta(name: "ColB"),
            ColumnMeta(name: "ColC"),
            ColumnMeta(name: "ColD")
        ]

        let history = OpHistory()

        // Move column 0 (A) to position 2 (after B, before C)
        let op = ReorderColumnsOp(sheetIndex: 0, fromColumn: 0, toColumn: 2)
        try history.execute(op, on: workbook)

        // After reorder: B, A, C, D
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "B1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "A1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 2, row: 0)), "C1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 3, row: 0)), "D1")

        XCTAssertEqual(sheet.columnMetas[0].name, "ColB")
        XCTAssertEqual(sheet.columnMetas[1].name, "ColA")
    }

    func testReorderColumnLeft() throws {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.cells = [
            ["A1", "B1", "C1", "D1"],
            ["A2", "B2", "C2", "D2"]
        ]

        let history = OpHistory()

        // Move column 3 (D) to position 1 (after A, before B)
        let op = ReorderColumnsOp(sheetIndex: 0, fromColumn: 3, toColumn: 1)
        try history.execute(op, on: workbook)

        // After reorder: A, D, B, C
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "A1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "D1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 2, row: 0)), "B1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 3, row: 0)), "C1")
    }

    func testReorderColumnUndo() throws {
        let workbook = Workbook()
        let sheet = workbook.sheets[0]
        sheet.cells = [
            ["A1", "B1", "C1"],
            ["A2", "B2", "C2"]
        ]

        let history = OpHistory()

        // Move column 0 to position 2
        let op = ReorderColumnsOp(sheetIndex: 0, fromColumn: 0, toColumn: 2)
        try history.execute(op, on: workbook)

        // Verify reorder happened
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "B1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "A1")

        // Undo
        _ = try history.undo(on: workbook)

        // Should be back to original
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "A1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "B1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 2, row: 0)), "C1")

        // Redo
        _ = try history.redo(on: workbook)
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 0, row: 0)), "B1")
        XCTAssertEqual(sheet.cell(at: CellAddress(column: 1, row: 0)), "A1")
    }
}
