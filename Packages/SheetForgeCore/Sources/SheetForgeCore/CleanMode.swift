import Foundation

/// A rule for cleaning data in a spreadsheet
public protocol CleaningRule: Sendable {
    var id: String { get }
    var name: String { get }
    var description: String { get }

    /// Check if this rule applies to the given cell value
    func applies(to value: String) -> Bool

    /// Transform the value according to this rule
    func transform(_ value: String) -> String
}

/// Preview of a single cell change
public struct CellChange: Sendable, Identifiable {
    public let id: String
    public let address: CellAddress
    public let oldValue: String
    public let newValue: String
    public let ruleName: String

    public init(address: CellAddress, oldValue: String, newValue: String, ruleName: String) {
        self.id = "\(address.description)-\(ruleName)"
        self.address = address
        self.oldValue = oldValue
        self.newValue = newValue
        self.ruleName = ruleName
    }
}

/// Result of running cleaning rules on a sheet
public struct CleaningPreview: Sendable {
    public let changes: [CellChange]
    public let affectedRows: Int
    public let affectedCells: Int

    public init(changes: [CellChange]) {
        self.changes = changes
        self.affectedRows = Set(changes.map { $0.address.row }).count
        self.affectedCells = changes.count
    }
}

// MARK: - Built-in Cleaning Rules

/// Trims leading and trailing whitespace
public struct TrimWhitespaceRule: CleaningRule {
    public let id = "trim_whitespace"
    public let name = "Trim Whitespace"
    public let description = "Remove leading and trailing spaces from text"

    public init() {}

    public func applies(to value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        return trimmed != value && !value.isEmpty
    }

    public func transform(_ value: String) -> String {
        return value.trimmingCharacters(in: .whitespaces)
    }
}

/// Normalizes multiple spaces to single space
public struct CollapseSpacesRule: CleaningRule {
    public let id = "collapse_spaces"
    public let name = "Collapse Spaces"
    public let description = "Replace multiple consecutive spaces with a single space"

    public init() {}

    public func applies(to value: String) -> Bool {
        return value.contains("  ") // Two or more spaces
    }

    public func transform(_ value: String) -> String {
        var result = value
        while result.contains("  ") {
            result = result.replacingOccurrences(of: "  ", with: " ")
        }
        return result
    }
}

/// Converts text to uppercase
public struct UppercaseRule: CleaningRule {
    public let id = "uppercase"
    public let name = "Uppercase"
    public let description = "Convert all text to uppercase"

    public init() {}

    public func applies(to value: String) -> Bool {
        return value.uppercased() != value && !value.isEmpty
    }

    public func transform(_ value: String) -> String {
        return value.uppercased()
    }
}

/// Converts text to lowercase
public struct LowercaseRule: CleaningRule {
    public let id = "lowercase"
    public let name = "Lowercase"
    public let description = "Convert all text to lowercase"

    public init() {}

    public func applies(to value: String) -> Bool {
        return value.lowercased() != value && !value.isEmpty
    }

    public func transform(_ value: String) -> String {
        return value.lowercased()
    }
}

/// Converts text to title case
public struct TitleCaseRule: CleaningRule {
    public let id = "title_case"
    public let name = "Title Case"
    public let description = "Capitalize the first letter of each word"

    public init() {}

    public func applies(to value: String) -> Bool {
        return value.capitalized != value && !value.isEmpty
    }

    public func transform(_ value: String) -> String {
        return value.capitalized
    }
}

/// Removes non-numeric characters from numbers
public struct CleanNumbersRule: CleaningRule {
    public let id = "clean_numbers"
    public let name = "Clean Numbers"
    public let description = "Remove currency symbols and formatting from numbers"

    public init() {}

    public func applies(to value: String) -> Bool {
        // Check if it looks like a formatted number
        let cleaned = cleanNumber(value)
        return cleaned != value && Double(cleaned) != nil
    }

    public func transform(_ value: String) -> String {
        return cleanNumber(value)
    }

    private func cleanNumber(_ value: String) -> String {
        // Remove common currency symbols and formatting
        var result = value
        let removeChars: [Character] = ["$", "€", "£", "¥", ",", " "]
        result = String(result.filter { !removeChars.contains($0) })

        // Handle parentheses for negative numbers
        if result.hasPrefix("(") && result.hasSuffix(")") {
            result = "-" + result.dropFirst().dropLast()
        }

        return result
    }
}

/// Standardizes date formats
public struct StandardizeDateRule: CleaningRule {
    public let id = "standardize_date"
    public let name = "Standardize Dates"
    public let description = "Convert dates to YYYY-MM-DD format"

    public init() {}

    public func applies(to value: String) -> Bool {
        // Check if we can parse it as a date
        return parseDate(value) != nil && !value.contains("-")
    }

    public func transform(_ value: String) -> String {
        guard let date = parseDate(value) else { return value }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func parseDate(_ value: String) -> Date? {
        let formats = [
            "MM/dd/yyyy", "dd/MM/yyyy", "M/d/yyyy", "d/M/yyyy",
            "MM-dd-yyyy", "dd-MM-yyyy",
            "MMM d, yyyy", "MMMM d, yyyy",
            "d MMM yyyy", "d MMMM yyyy"
        ]

        for format in formats {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            formatter.locale = Locale(identifier: "en_US")
            if let date = formatter.date(from: value) {
                return date
            }
        }
        return nil
    }
}

/// Removes duplicate rows
public struct RemoveDuplicatesRule: CleaningRule {
    public let id = "remove_duplicates"
    public let name = "Mark Duplicates"
    public let description = "Mark duplicate values in the selected column"

    public init() {}

    public func applies(to value: String) -> Bool {
        // This rule is special - it needs context from the whole column
        return false
    }

    public func transform(_ value: String) -> String {
        return value
    }
}

/// Removes empty rows
public struct RemoveEmptyRule: CleaningRule {
    public let id = "remove_empty"
    public let name = "Remove Empty Values"
    public let description = "Replace empty cells with a placeholder or remove empty rows"

    private let placeholder: String

    public init(placeholder: String = "") {
        self.placeholder = placeholder
    }

    public func applies(to value: String) -> Bool {
        return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !placeholder.isEmpty
    }

    public func transform(_ value: String) -> String {
        return placeholder
    }
}

/// Finds and replaces text
public struct FindReplaceRule: CleaningRule {
    public let id: String
    public let name: String
    public let description: String

    private let find: String
    private let replace: String
    private let caseSensitive: Bool
    private let useRegex: Bool

    public init(find: String, replace: String, caseSensitive: Bool = false, useRegex: Bool = false) {
        self.id = "find_replace_\(find.hashValue)"
        self.name = "Find & Replace"
        self.description = "Replace '\(find)' with '\(replace)'"
        self.find = find
        self.replace = replace
        self.caseSensitive = caseSensitive
        self.useRegex = useRegex
    }

    public func applies(to value: String) -> Bool {
        if useRegex {
            let options: NSRegularExpression.Options = caseSensitive ? [] : .caseInsensitive
            guard let regex = try? NSRegularExpression(pattern: find, options: options) else {
                return false
            }
            return regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil
        } else {
            if caseSensitive {
                return value.contains(find)
            } else {
                return value.localizedCaseInsensitiveContains(find)
            }
        }
    }

    public func transform(_ value: String) -> String {
        if useRegex {
            let options: NSRegularExpression.Options = caseSensitive ? [] : .caseInsensitive
            guard let regex = try? NSRegularExpression(pattern: find, options: options) else {
                return value
            }
            return regex.stringByReplacingMatches(in: value, range: NSRange(value.startIndex..., in: value), withTemplate: replace)
        } else {
            if caseSensitive {
                return value.replacingOccurrences(of: find, with: replace)
            } else {
                return value.replacingOccurrences(of: find, with: replace, options: .caseInsensitive)
            }
        }
    }
}

// MARK: - Cleaning Engine

/// Manages the cleaning process with preview and apply workflow
public final class CleaningEngine: @unchecked Sendable {
    public init() {}

    /// Generate a preview of changes that would be made
    public func preview(rules: [any CleaningRule], on sheet: Sheet, range: RangeAddress? = nil) -> CleaningPreview {
        var changes: [CellChange] = []

        let effectiveRange = range ?? RangeAddress(
            start: CellAddress(column: 0, row: 0),
            end: CellAddress(column: max(0, sheet.columnCount - 1), row: max(0, sheet.rowCount - 1))
        )

        for row in effectiveRange.start.row...effectiveRange.end.row {
            for col in effectiveRange.start.column...effectiveRange.end.column {
                let address = CellAddress(column: col, row: row)
                var currentValue = sheet.cell(at: address)

                // Skip formulas
                if currentValue.hasPrefix("=") { continue }

                for rule in rules {
                    if rule.applies(to: currentValue) {
                        let newValue = rule.transform(currentValue)
                        if newValue != currentValue {
                            changes.append(CellChange(
                                address: address,
                                oldValue: currentValue,
                                newValue: newValue,
                                ruleName: rule.name
                            ))
                            currentValue = newValue
                        }
                    }
                }
            }
        }

        return CleaningPreview(changes: changes)
    }

    /// Apply the preview changes to the workbook
    public func apply(preview: CleaningPreview, to workbook: Workbook, sheetIndex: Int, history: OpHistory) {
        guard !preview.changes.isEmpty else { return }

        // Group changes by contiguous ranges for efficiency
        for change in preview.changes {
            let range = RangeAddress(start: change.address, end: change.address)
            let op = EditCellsOp.capturing(
                sheetIndex: sheetIndex,
                range: range,
                newValues: [[change.newValue]],
                from: workbook
            )
            try? history.execute(op, on: workbook)
        }
    }

    /// Get all available cleaning rules
    public func availableRules() -> [any CleaningRule] {
        return [
            TrimWhitespaceRule(),
            CollapseSpacesRule(),
            UppercaseRule(),
            LowercaseRule(),
            TitleCaseRule(),
            CleanNumbersRule(),
            StandardizeDateRule()
        ]
    }
}
