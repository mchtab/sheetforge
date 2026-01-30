// SheetForgeIO - File I/O operations for SheetForge
// This module handles reading and writing XLSX, CSV, and TSV files.

import Foundation
import SheetForgeCore

/// Main entry point for file operations
public enum SheetForgeIO {
    /// Load a workbook from a file URL
    public static func load(from url: URL) throws -> SheetForgeCore.Workbook {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "xlsx":
            return try XLSXCodec.load(from: url)
        case "csv":
            return try CSVCodec.load(from: url, delimiter: ",")
        case "tsv":
            return try CSVCodec.load(from: url, delimiter: "\t")
        default:
            throw IOError.unsupportedFormat(ext)
        }
    }

    /// Save a workbook to a file URL
    public static func save(_ workbook: SheetForgeCore.Workbook, to url: URL) throws {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "xlsx":
            try XLSXCodec.save(workbook, to: url)
        case "csv":
            try CSVCodec.save(workbook, to: url, delimiter: ",")
        case "tsv":
            try CSVCodec.save(workbook, to: url, delimiter: "\t")
        default:
            throw IOError.unsupportedFormat(ext)
        }
    }
}

/// Errors that can occur during file I/O
public enum IOError: Error, LocalizedError {
    case unsupportedFormat(String)
    case readFailed(String)
    case writeFailed(String)
    case invalidFile(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return "Unsupported file format: \(ext)"
        case .readFailed(let msg):
            return "Failed to read file: \(msg)"
        case .writeFailed(let msg):
            return "Failed to write file: \(msg)"
        case .invalidFile(let msg):
            return "Invalid file: \(msg)"
        }
    }
}
