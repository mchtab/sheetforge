import Foundation

/// A key for identifying a cell across sheets
public struct CellKey: Hashable, Sendable {
    public let sheetIndex: Int
    public let address: CellAddress

    public init(sheetIndex: Int, address: CellAddress) {
        self.sheetIndex = sheetIndex
        self.address = address
    }
}

/// Calculation engine that manages formula evaluation and dependency tracking
public final class CalcEngine: @unchecked Sendable {
    private let parser = FormulaParser()
    private let evaluator = FormulaEvaluator()

    /// Dependency graph: maps cell -> cells it depends on
    private var dependencies: [CellKey: Set<CellKey>] = [:]

    /// Reverse dependency graph: maps cell -> cells that depend on it
    private var dependents: [CellKey: Set<CellKey>] = [:]

    /// Cache of computed values
    private var cache: [CellKey: CellValue] = [:]

    /// Set of cells currently being evaluated (for circular reference detection)
    private var evaluating: Set<CellKey> = []

    public init() {}

    // MARK: - Public API

    /// Recalculate all formulas in the workbook
    public func recalculate(_ workbook: Workbook) {
        // Clear caches
        cache.removeAll()
        dependencies.removeAll()
        dependents.removeAll()

        // Build dependency graph and calculate all cells
        for (sheetIndex, sheet) in workbook.sheets.enumerated() {
            for row in 0..<sheet.rowCount {
                for col in 0..<sheet.columnCount {
                    let addr = CellAddress(column: col, row: row)
                    let key = CellKey(sheetIndex: sheetIndex, address: addr)
                    _ = getValue(key, workbook: workbook)
                }
            }
        }
    }

    /// Recalculate cells affected by a change at the given address
    public func recalculateAffected(by changedCells: Set<CellKey>, workbook: Workbook) {
        // Invalidate cache for changed cells and their dependents
        var toInvalidate = changedCells
        var visited = Set<CellKey>()

        while !toInvalidate.isEmpty {
            let key = toInvalidate.removeFirst()
            if visited.contains(key) { continue }
            visited.insert(key)

            cache.removeValue(forKey: key)

            if let deps = dependents[key] {
                toInvalidate.formUnion(deps)
            }
        }

        // Recalculate invalidated cells
        for key in visited {
            _ = getValue(key, workbook: workbook)
        }
    }

    /// Get the computed value for a cell
    public func getValue(_ key: CellKey, workbook: Workbook) -> CellValue {
        // Check cache
        if let cached = cache[key] {
            return cached
        }

        // Check for circular reference
        if evaluating.contains(key) {
            return .error(.circular)
        }

        evaluating.insert(key)
        defer { evaluating.remove(key) }

        // Get the cell content
        guard key.sheetIndex < workbook.sheets.count else {
            return .empty
        }

        let sheet = workbook.sheets[key.sheetIndex]
        let raw = sheet.cell(at: key.address)

        let value: CellValue
        if raw.hasPrefix("=") {
            // Parse and evaluate formula
            let formula = String(raw.dropFirst())
            let ast = parser.parse(formula)

            // Extract dependencies
            let deps = extractDependencies(ast, currentSheet: key.sheetIndex, workbook: workbook)
            dependencies[key] = deps

            // Update reverse dependencies
            for dep in deps {
                var existing = dependents[dep] ?? Set()
                existing.insert(key)
                dependents[dep] = existing
            }

            // Create context and evaluate
            let context = WorkbookFormulaContext(engine: self, workbook: workbook, currentSheet: key.sheetIndex)
            value = evaluator.evaluate(ast, context: context)
        } else {
            // Parse as literal value
            value = parseValue(raw)
        }

        cache[key] = value
        return value
    }

    /// Get the display string for a cell
    public func getDisplayValue(_ key: CellKey, workbook: Workbook) -> String {
        return getValue(key, workbook: workbook).displayString
    }

    /// Get all cells that the given cell depends on
    public func getDependencies(for key: CellKey) -> Set<CellKey> {
        return dependencies[key] ?? Set()
    }

    /// Get all cells that depend on the given cell
    public func getDependents(of key: CellKey) -> Set<CellKey> {
        return dependents[key] ?? Set()
    }

    /// Clear the calculation cache
    public func clearCache() {
        cache.removeAll()
    }

    // MARK: - Private Methods

    private func parseValue(_ raw: String) -> CellValue {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)

        if trimmed.isEmpty {
            return .empty
        }

        // Try parsing as number
        if let num = Double(trimmed) {
            return .number(num)
        }

        // Try parsing as boolean
        let upper = trimmed.uppercased()
        if upper == "TRUE" {
            return .bool(true)
        }
        if upper == "FALSE" {
            return .bool(false)
        }

        // Try parsing as date (common formats)
        let dateFormats = ["yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy", "yyyy/MM/dd"]
        for format in dateFormats {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) {
                return .date(date)
            }
        }

        // Default to text
        return .text(trimmed)
    }

    private func extractDependencies(_ node: FormulaNode, currentSheet: Int, workbook: Workbook) -> Set<CellKey> {
        var deps = Set<CellKey>()

        switch node {
        case .literal, .error:
            break

        case .cellRef(let addr):
            deps.insert(CellKey(sheetIndex: currentSheet, address: addr))

        case .rangeRef(let range):
            for addr in range.allAddresses {
                deps.insert(CellKey(sheetIndex: currentSheet, address: addr))
            }

        case .sheetCellRef(let sheetName, let addr):
            if let sheetIdx = workbook.sheets.firstIndex(where: { $0.name == sheetName }) {
                deps.insert(CellKey(sheetIndex: sheetIdx, address: addr))
            }

        case .sheetRangeRef(let sheetName, let range):
            if let sheetIdx = workbook.sheets.firstIndex(where: { $0.name == sheetName }) {
                for addr in range.allAddresses {
                    deps.insert(CellKey(sheetIndex: sheetIdx, address: addr))
                }
            }

        case .functionCall(_, let args):
            for arg in args {
                deps.formUnion(extractDependencies(arg, currentSheet: currentSheet, workbook: workbook))
            }

        case .binaryOp(let left, _, let right):
            deps.formUnion(extractDependencies(left, currentSheet: currentSheet, workbook: workbook))
            deps.formUnion(extractDependencies(right, currentSheet: currentSheet, workbook: workbook))

        case .unaryOp(_, let operand):
            deps.formUnion(extractDependencies(operand, currentSheet: currentSheet, workbook: workbook))
        }

        return deps
    }
}

// MARK: - Workbook Formula Context

/// Provides access to workbook data for formula evaluation
private struct WorkbookFormulaContext: FormulaContext {
    let engine: CalcEngine
    let workbook: Workbook
    let currentSheet: Int

    func getValue(at address: CellAddress) -> CellValue {
        let key = CellKey(sheetIndex: currentSheet, address: address)
        return engine.getValue(key, workbook: workbook)
    }

    func getValue(at address: CellAddress, sheet: String) -> CellValue {
        guard let sheetIdx = workbook.sheets.firstIndex(where: { $0.name == sheet }) else {
            return .error(.reference)
        }
        let key = CellKey(sheetIndex: sheetIdx, address: address)
        return engine.getValue(key, workbook: workbook)
    }

    func getRange(range: RangeAddress) -> [[CellValue]] {
        var result: [[CellValue]] = []
        for row in range.start.row...range.end.row {
            var rowValues: [CellValue] = []
            for col in range.start.column...range.end.column {
                let addr = CellAddress(column: col, row: row)
                rowValues.append(getValue(at: addr))
            }
            result.append(rowValues)
        }
        return result
    }

    func getRange(range: RangeAddress, sheet: String) -> [[CellValue]] {
        guard let sheetIdx = workbook.sheets.firstIndex(where: { $0.name == sheet }) else {
            return []
        }
        var result: [[CellValue]] = []
        for row in range.start.row...range.end.row {
            var rowValues: [CellValue] = []
            for col in range.start.column...range.end.column {
                let addr = CellAddress(column: col, row: row)
                let key = CellKey(sheetIndex: sheetIdx, address: addr)
                rowValues.append(engine.getValue(key, workbook: workbook))
            }
            result.append(rowValues)
        }
        return result
    }
}

