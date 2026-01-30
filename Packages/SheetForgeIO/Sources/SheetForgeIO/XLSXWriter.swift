import Foundation
import SheetForgeCore

/// Writes workbooks to XLSX format
public class XLSXWriter {
    private let workbook: SheetForgeCore.Workbook
    private var sharedStrings: [String] = []
    private var stringIndices: [String: Int] = [:]

    public init(workbook: SheetForgeCore.Workbook) {
        self.workbook = workbook
    }

    public func write(to url: URL) throws {
        // Build shared strings table
        buildSharedStrings()

        // Create temporary directory for XLSX contents
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        // Create XLSX structure
        try createContentTypes(in: tempDir)
        try createRels(in: tempDir)
        try createWorkbook(in: tempDir)
        try createWorkbookRels(in: tempDir)
        try createSharedStrings(in: tempDir)
        try createStyles(in: tempDir)

        for (index, sheet) in workbook.sheets.enumerated() {
            try createWorksheet(sheet, index: index, in: tempDir)
        }

        // Create ZIP file
        try createZip(from: tempDir, to: url)
    }

    // MARK: - Private Methods

    private func buildSharedStrings() {
        sharedStrings = []
        stringIndices = [:]

        for sheet in workbook.sheets {
            for row in sheet.cells {
                for cell in row {
                    // Only add non-formula text values to shared strings
                    if !cell.isEmpty && !cell.hasPrefix("=") && Double(cell) == nil {
                        if stringIndices[cell] == nil {
                            stringIndices[cell] = sharedStrings.count
                            sharedStrings.append(cell)
                        }
                    }
                }
            }
        }
    }

    private func createContentTypes(in dir: URL) throws {
        var xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
            <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
            <Default Extension="xml" ContentType="application/xml"/>
            <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
            <Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>
            <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>

        """

        for (index, _) in workbook.sheets.enumerated() {
            xml += """
                <Override PartName="/xl/worksheets/sheet\(index + 1).xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>

            """
        }

        xml += "</Types>"

        try xml.write(to: dir.appendingPathComponent("[Content_Types].xml"), atomically: true, encoding: .utf8)
    }

    private func createRels(in dir: URL) throws {
        let relsDir = dir.appendingPathComponent("_rels")
        try FileManager.default.createDirectory(at: relsDir, withIntermediateDirectories: true)

        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
            <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """

        try xml.write(to: relsDir.appendingPathComponent(".rels"), atomically: true, encoding: .utf8)
    }

    private func createWorkbook(in dir: URL) throws {
        let xlDir = dir.appendingPathComponent("xl")
        try FileManager.default.createDirectory(at: xlDir, withIntermediateDirectories: true)

        var xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
            <sheets>

        """

        for (index, sheet) in workbook.sheets.enumerated() {
            let escapedName = escapeXML(sheet.name)
            xml += """
                <sheet name="\(escapedName)" sheetId="\(index + 1)" r:id="rId\(index + 1)"/>

            """
        }

        xml += """
            </sheets>
        </workbook>
        """

        try xml.write(to: xlDir.appendingPathComponent("workbook.xml"), atomically: true, encoding: .utf8)
    }

    private func createWorkbookRels(in dir: URL) throws {
        let relsDir = dir.appendingPathComponent("xl/_rels")
        try FileManager.default.createDirectory(at: relsDir, withIntermediateDirectories: true)

        var xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
            <Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
            <Relationship Id="rIdStrings" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>

        """

        for (index, _) in workbook.sheets.enumerated() {
            xml += """
            <Relationship Id="rId\(index + 1)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet\(index + 1).xml"/>

            """
        }

        xml += "</Relationships>"

        try xml.write(to: relsDir.appendingPathComponent("workbook.xml.rels"), atomically: true, encoding: .utf8)
    }

    private func createSharedStrings(in dir: URL) throws {
        let xlDir = dir.appendingPathComponent("xl")

        var xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="\(sharedStrings.count)" uniqueCount="\(sharedStrings.count)">

        """

        for str in sharedStrings {
            xml += "<si><t>\(escapeXML(str))</t></si>\n"
        }

        xml += "</sst>"

        try xml.write(to: xlDir.appendingPathComponent("sharedStrings.xml"), atomically: true, encoding: .utf8)
    }

    private func createStyles(in dir: URL) throws {
        let xlDir = dir.appendingPathComponent("xl")

        // Minimal styles with a date format
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
            <numFmts count="1">
                <numFmt numFmtId="164" formatCode="yyyy-mm-dd"/>
            </numFmts>
            <fonts count="1">
                <font>
                    <sz val="11"/>
                    <name val="Calibri"/>
                </font>
            </fonts>
            <fills count="2">
                <fill><patternFill patternType="none"/></fill>
                <fill><patternFill patternType="gray125"/></fill>
            </fills>
            <borders count="1">
                <border><left/><right/><top/><bottom/><diagonal/></border>
            </borders>
            <cellStyleXfs count="1">
                <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
            </cellStyleXfs>
            <cellXfs count="2">
                <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
                <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
            </cellXfs>
        </styleSheet>
        """

        try xml.write(to: xlDir.appendingPathComponent("styles.xml"), atomically: true, encoding: .utf8)
    }

    private func createWorksheet(_ sheet: SheetForgeCore.Sheet, index: Int, in dir: URL) throws {
        let worksheetsDir = dir.appendingPathComponent("xl/worksheets")
        try FileManager.default.createDirectory(at: worksheetsDir, withIntermediateDirectories: true)

        var xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
            <sheetData>

        """

        for (rowIndex, row) in sheet.cells.enumerated() {
            let rowNum = rowIndex + 1
            xml += "<row r=\"\(rowNum)\">\n"

            for (colIndex, cellValue) in row.enumerated() {
                if cellValue.isEmpty { continue }

                let colLetter = columnLetter(for: colIndex)
                let cellRef = "\(colLetter)\(rowNum)"

                if cellValue.hasPrefix("=") {
                    // Formula cell
                    let formula = String(cellValue.dropFirst())
                    xml += "<c r=\"\(cellRef)\"><f>\(escapeXML(formula))</f></c>\n"
                } else if let number = Double(cellValue) {
                    // Numeric cell
                    xml += "<c r=\"\(cellRef)\"><v>\(number)</v></c>\n"
                } else if let stringIndex = stringIndices[cellValue] {
                    // Shared string cell
                    xml += "<c r=\"\(cellRef)\" t=\"s\"><v>\(stringIndex)</v></c>\n"
                } else {
                    // Inline string (fallback)
                    xml += "<c r=\"\(cellRef)\" t=\"inlineStr\"><is><t>\(escapeXML(cellValue))</t></is></c>\n"
                }
            }

            xml += "</row>\n"
        }

        xml += """
            </sheetData>
        </worksheet>
        """

        try xml.write(to: worksheetsDir.appendingPathComponent("sheet\(index + 1).xml"), atomically: true, encoding: .utf8)
    }

    private func createZip(from sourceDir: URL, to destURL: URL) throws {
        // Remove existing file if present
        try? FileManager.default.removeItem(at: destURL)

        // Use zip command line tool (available on macOS)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.arguments = ["-r", destURL.path, "."]
        process.currentDirectoryURL = sourceDir

        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            throw IOError.writeFailed("Failed to create ZIP archive")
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

    private func escapeXML(_ string: String) -> String {
        var result = string
        result = result.replacingOccurrences(of: "&", with: "&amp;")
        result = result.replacingOccurrences(of: "<", with: "&lt;")
        result = result.replacingOccurrences(of: ">", with: "&gt;")
        result = result.replacingOccurrences(of: "\"", with: "&quot;")
        result = result.replacingOccurrences(of: "'", with: "&apos;")
        return result
    }
}
