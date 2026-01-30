import XCTest
@testable import SheetForgeIO
@testable import SheetForgeCore

final class CSVCodecTests: XCTestCase {
    func testDelimiterDetection() {
        let csvContent = "a,b,c\n1,2,3"
        XCTAssertEqual(CSVCodec.detectDelimiter(in: csvContent), ",")

        let tsvContent = "a\tb\tc\n1\t2\t3"
        XCTAssertEqual(CSVCodec.detectDelimiter(in: tsvContent), "\t")

        let semicolonContent = "a;b;c\n1;2;3"
        XCTAssertEqual(CSVCodec.detectDelimiter(in: semicolonContent), ";")
    }

    func testCSVRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let csvURL = tempDir.appendingPathComponent("test.csv")

        defer {
            try? FileManager.default.removeItem(at: csvURL)
        }

        // Create test content
        let content = "Name,Age,City\nAlice,30,\"New York\"\nBob,25,\"Los Angeles\""
        try content.write(to: csvURL, atomically: true, encoding: .utf8)

        // Load
        let workbook = try CSVCodec.load(from: csvURL, delimiter: ",")
        XCTAssertEqual(workbook.sheets.count, 1)
        XCTAssertEqual(workbook.sheets[0].cells.count, 3)
        XCTAssertEqual(workbook.sheets[0].cells[0], ["Name", "Age", "City"])
        XCTAssertEqual(workbook.sheets[0].cells[1][2], "New York")

        // Save
        let outputURL = tempDir.appendingPathComponent("output.csv")
        defer {
            try? FileManager.default.removeItem(at: outputURL)
        }

        try CSVCodec.save(workbook, to: outputURL, delimiter: ",")

        // Reload and verify
        let reloaded = try CSVCodec.load(from: outputURL, delimiter: ",")
        XCTAssertEqual(reloaded.sheets[0].cells[0], ["Name", "Age", "City"])
    }
}

final class XLSXCodecTests: XCTestCase {
    func testXLSXRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let xlsxURL = tempDir.appendingPathComponent("test_roundtrip.xlsx")

        defer {
            try? FileManager.default.removeItem(at: xlsxURL)
        }

        // Create a workbook with multiple sheets
        let workbook = Workbook(sheets: [])
        let sheet1 = Sheet(name: "Data")
        sheet1.cells = [
            ["Name", "Value"],
            ["Test", "123"],
            ["Formula", "=SUM(B2:B2)"]
        ]
        workbook.sheets.append(sheet1)
        workbook.viewStates.append(SheetViewState())

        let sheet2 = Sheet(name: "Summary")
        sheet2.cells = [
            ["Total", "=Data!B2"]
        ]
        workbook.sheets.append(sheet2)
        workbook.viewStates.append(SheetViewState())

        // Save
        try XLSXCodec.save(workbook, to: xlsxURL)

        // Verify file exists
        XCTAssertTrue(FileManager.default.fileExists(atPath: xlsxURL.path))

        // Load and verify
        let reloaded = try XLSXCodec.load(from: xlsxURL)
        XCTAssertEqual(reloaded.sheets.count, 2)
        XCTAssertEqual(reloaded.sheets[0].name, "Data")
        XCTAssertEqual(reloaded.sheets[1].name, "Summary")

        // Verify formula preserved
        XCTAssertEqual(reloaded.sheets[0].cells[2][1], "=SUM(B2:B2)")
    }
}
