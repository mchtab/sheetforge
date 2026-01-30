import SwiftUI
import UniformTypeIdentifiers
import SheetForgeCore
import SheetForgeIO
import SheetForgeUI

struct SheetForgeDocument: FileDocument {
    var workbook: Workbook

    static var readableContentTypes: [UTType] {
        [.xlsx, .commaSeparatedText, .tabSeparatedText]
    }

    static var writableContentTypes: [UTType] {
        [.xlsx, .commaSeparatedText, .tabSeparatedText]
    }

    init() {
        self.workbook = Workbook()
    }

    init(workbook: Workbook) {
        self.workbook = workbook
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }

        // Write data to temp file for loading
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = configuration.file.filename ?? "temp"
        let tempURL = tempDir.appendingPathComponent(fileName)

        try data.write(to: tempURL)
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }

        self.workbook = try SheetForgeIO.load(from: tempURL)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let tempDir = FileManager.default.temporaryDirectory
        let fileName: String
        let contentType = configuration.contentType

        if contentType == .xlsx {
            fileName = "export.xlsx"
        } else if contentType == .tabSeparatedText {
            fileName = "export.tsv"
        } else {
            fileName = "export.csv"
        }

        let tempURL = tempDir.appendingPathComponent(fileName)

        try SheetForgeIO.save(workbook, to: tempURL)

        let data = try Data(contentsOf: tempURL)
        try? FileManager.default.removeItem(at: tempURL)

        return FileWrapper(regularFileWithContents: data)
    }
}

extension UTType {
    static var xlsx: UTType {
        UTType(filenameExtension: "xlsx") ?? .data
    }
}
