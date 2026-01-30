import Foundation

/// Context for formula evaluation providing access to cell values
public protocol FormulaContext: Sendable {
    func getValue(at address: CellAddress) -> CellValue
    func getValue(at address: CellAddress, sheet: String) -> CellValue
    func getRange(range: RangeAddress) -> [[CellValue]]
    func getRange(range: RangeAddress, sheet: String) -> [[CellValue]]
}

/// Evaluates formula AST nodes to produce cell values
public final class FormulaEvaluator: @unchecked Sendable {
    public init() {}

    /// Evaluate a formula node in the given context
    public func evaluate(_ node: FormulaNode, context: FormulaContext) -> CellValue {
        switch node {
        case .literal(let value):
            return value

        case .cellRef(let addr):
            return context.getValue(at: addr)

        case .rangeRef(let range):
            // For a range used as a single value, return top-left
            let values = context.getRange(range: range)
            return values.first?.first ?? .empty

        case .sheetCellRef(let sheet, let addr):
            return context.getValue(at: addr, sheet: sheet)

        case .sheetRangeRef(let sheet, let range):
            let values = context.getRange(range: range, sheet: sheet)
            return values.first?.first ?? .empty

        case .functionCall(let name, let args):
            return evaluateFunction(name, args: args, context: context)

        case .binaryOp(let left, let op, let right):
            return evaluateBinaryOp(left, op: op, right: right, context: context)

        case .unaryOp(let op, let operand):
            return evaluateUnaryOp(op, operand: operand, context: context)

        case .error(let err):
            return .error(err)
        }
    }

    // MARK: - Binary Operations

    private func evaluateBinaryOp(_ left: FormulaNode, op: String, right: FormulaNode, context: FormulaContext) -> CellValue {
        let leftVal = evaluate(left, context: context)
        let rightVal = evaluate(right, context: context)

        // Propagate errors
        if case .error(let e) = leftVal { return .error(e) }
        if case .error(let e) = rightVal { return .error(e) }

        switch op {
        case "+":
            guard let l = toNumber(leftVal), let r = toNumber(rightVal) else {
                return .error(.value)
            }
            return .number(l + r)

        case "-":
            guard let l = toNumber(leftVal), let r = toNumber(rightVal) else {
                return .error(.value)
            }
            return .number(l - r)

        case "*":
            guard let l = toNumber(leftVal), let r = toNumber(rightVal) else {
                return .error(.value)
            }
            return .number(l * r)

        case "/":
            guard let l = toNumber(leftVal), let r = toNumber(rightVal) else {
                return .error(.value)
            }
            if r == 0 {
                return .error(.divisionByZero)
            }
            return .number(l / r)

        case "^":
            guard let l = toNumber(leftVal), let r = toNumber(rightVal) else {
                return .error(.value)
            }
            return .number(pow(l, r))

        case "&":
            return .text(toString(leftVal) + toString(rightVal))

        case "=":
            return .bool(compare(leftVal, rightVal) == 0)

        case "<>":
            return .bool(compare(leftVal, rightVal) != 0)

        case "<":
            return .bool(compare(leftVal, rightVal) < 0)

        case ">":
            return .bool(compare(leftVal, rightVal) > 0)

        case "<=":
            return .bool(compare(leftVal, rightVal) <= 0)

        case ">=":
            return .bool(compare(leftVal, rightVal) >= 0)

        default:
            return .error(.value)
        }
    }

    private func evaluateUnaryOp(_ op: String, operand: FormulaNode, context: FormulaContext) -> CellValue {
        let val = evaluate(operand, context: context)

        if case .error(let e) = val { return .error(e) }

        switch op {
        case "-":
            guard let n = toNumber(val) else { return .error(.value) }
            return .number(-n)
        default:
            return .error(.value)
        }
    }

    // MARK: - Function Evaluation

    private func evaluateFunction(_ name: String, args: [FormulaNode], context: FormulaContext) -> CellValue {
        switch name {
        // Math functions
        case "SUM":
            return sumFunction(args, context: context)
        case "AVERAGE":
            return averageFunction(args, context: context)
        case "MIN":
            return minFunction(args, context: context)
        case "MAX":
            return maxFunction(args, context: context)
        case "COUNT":
            return countFunction(args, context: context)
        case "COUNTA":
            return countaFunction(args, context: context)
        case "ABS":
            return absFunction(args, context: context)
        case "ROUND":
            return roundFunction(args, context: context)
        case "FLOOR":
            return floorFunction(args, context: context)
        case "CEILING":
            return ceilingFunction(args, context: context)
        case "INT":
            return intFunction(args, context: context)
        case "SQRT":
            return sqrtFunction(args, context: context)
        case "POWER":
            return powerFunction(args, context: context)
        case "MOD":
            return modFunction(args, context: context)
        case "LOG":
            return logFunction(args, context: context)
        case "LOG10":
            return log10Function(args, context: context)
        case "LN":
            return lnFunction(args, context: context)
        case "EXP":
            return expFunction(args, context: context)
        case "PI":
            return .number(Double.pi)
        case "RAND":
            return .number(Double.random(in: 0..<1))

        // Text functions
        case "CONCAT", "CONCATENATE":
            return concatFunction(args, context: context)
        case "LEFT":
            return leftFunction(args, context: context)
        case "RIGHT":
            return rightFunction(args, context: context)
        case "MID":
            return midFunction(args, context: context)
        case "LEN":
            return lenFunction(args, context: context)
        case "TRIM":
            return trimFunction(args, context: context)
        case "UPPER":
            return upperFunction(args, context: context)
        case "LOWER":
            return lowerFunction(args, context: context)
        case "PROPER":
            return properFunction(args, context: context)
        case "SUBSTITUTE":
            return substituteFunction(args, context: context)
        case "REPLACE":
            return replaceFunction(args, context: context)
        case "FIND":
            return findFunction(args, context: context)
        case "SEARCH":
            return searchFunction(args, context: context)
        case "REPT":
            return reptFunction(args, context: context)
        case "TEXT":
            return textFunction(args, context: context)
        case "VALUE":
            return valueFunction(args, context: context)

        // Logical functions
        case "IF":
            return ifFunction(args, context: context)
        case "AND":
            return andFunction(args, context: context)
        case "OR":
            return orFunction(args, context: context)
        case "NOT":
            return notFunction(args, context: context)
        case "IFERROR":
            return iferrorFunction(args, context: context)
        case "IFNA":
            return ifnaFunction(args, context: context)
        case "IFS":
            return ifsFunction(args, context: context)

        // Lookup functions
        case "VLOOKUP":
            return vlookupFunction(args, context: context)
        case "HLOOKUP":
            return hlookupFunction(args, context: context)
        case "INDEX":
            return indexFunction(args, context: context)
        case "MATCH":
            return matchFunction(args, context: context)

        // Statistical functions
        case "SUMIF":
            return sumifFunction(args, context: context)
        case "COUNTIF":
            return countifFunction(args, context: context)
        case "AVERAGEIF":
            return averageifFunction(args, context: context)

        // Date functions
        case "TODAY":
            return .date(Date())
        case "NOW":
            return .date(Date())
        case "YEAR":
            return yearFunction(args, context: context)
        case "MONTH":
            return monthFunction(args, context: context)
        case "DAY":
            return dayFunction(args, context: context)
        case "DATE":
            return dateFunction(args, context: context)

        // Info functions
        case "ISBLANK":
            return isblankFunction(args, context: context)
        case "ISERROR":
            return iserrorFunction(args, context: context)
        case "ISNUMBER":
            return isnumberFunction(args, context: context)
        case "ISTEXT":
            return istextFunction(args, context: context)

        default:
            return .error(.name)
        }
    }

    // MARK: - Math Functions

    private func sumFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        var sum: Double = 0
        for val in collectNumericValues(args, context: context) {
            sum += val
        }
        return .number(sum)
    }

    private func averageFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        let values = collectNumericValues(args, context: context)
        guard !values.isEmpty else { return .error(.divisionByZero) }
        return .number(values.reduce(0, +) / Double(values.count))
    }

    private func minFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        let values = collectNumericValues(args, context: context)
        guard let minVal = values.min() else { return .number(0) }
        return .number(minVal)
    }

    private func maxFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        let values = collectNumericValues(args, context: context)
        guard let maxVal = values.max() else { return .number(0) }
        return .number(maxVal)
    }

    private func countFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        var count = 0
        for arg in args {
            let vals = collectAllValues(arg, context: context)
            for val in vals {
                if case .number = val { count += 1 }
            }
        }
        return .number(Double(count))
    }

    private func countaFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        var count = 0
        for arg in args {
            let vals = collectAllValues(arg, context: context)
            for val in vals {
                if case .empty = val { continue }
                count += 1
            }
        }
        return .number(Double(count))
    }

    private func absFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        return .number(abs(n))
    }

    private func roundFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        let digits = args.count >= 2 ? Int(toNumber(evaluate(args[1], context: context)) ?? 0) : 0
        let multiplier = pow(10.0, Double(digits))
        return .number((n * multiplier).rounded() / multiplier)
    }

    private func floorFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        let sig = args.count >= 2 ? (toNumber(evaluate(args[1], context: context)) ?? 1) : 1
        if sig == 0 { return .error(.divisionByZero) }
        return .number(Foundation.floor(n / sig) * sig)
    }

    private func ceilingFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        let sig = args.count >= 2 ? (toNumber(evaluate(args[1], context: context)) ?? 1) : 1
        if sig == 0 { return .error(.divisionByZero) }
        return .number(Foundation.ceil(n / sig) * sig)
    }

    private func intFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        return .number(Foundation.floor(n))
    }

    private func sqrtFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        if n < 0 { return .error(.value) }
        return .number(Foundation.sqrt(n))
    }

    private func powerFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2,
              let base = toNumber(evaluate(args[0], context: context)),
              let exp = toNumber(evaluate(args[1], context: context)) else {
            return .error(.value)
        }
        return .number(pow(base, exp))
    }

    private func modFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2,
              let n = toNumber(evaluate(args[0], context: context)),
              let d = toNumber(evaluate(args[1], context: context)) else {
            return .error(.value)
        }
        if d == 0 { return .error(.divisionByZero) }
        return .number(n.truncatingRemainder(dividingBy: d))
    }

    private func logFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        if n <= 0 { return .error(.value) }
        let base = args.count >= 2 ? (toNumber(evaluate(args[1], context: context)) ?? 10) : 10
        if base <= 0 || base == 1 { return .error(.value) }
        return .number(Foundation.log(n) / Foundation.log(base))
    }

    private func log10Function(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        if n <= 0 { return .error(.value) }
        return .number(Foundation.log10(n))
    }

    private func lnFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        if n <= 0 { return .error(.value) }
        return .number(Foundation.log(n))
    }

    private func expFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1, let n = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        return .number(Foundation.exp(n))
    }

    // MARK: - Text Functions

    private func concatFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        var result = ""
        for arg in args {
            result += toString(evaluate(arg, context: context))
        }
        return .text(result)
    }

    private func leftFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        let count = args.count >= 2 ? Int(toNumber(evaluate(args[1], context: context)) ?? 1) : 1
        guard count >= 0 else { return .error(.value) }
        return .text(String(text.prefix(count)))
    }

    private func rightFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        let count = args.count >= 2 ? Int(toNumber(evaluate(args[1], context: context)) ?? 1) : 1
        guard count >= 0 else { return .error(.value) }
        return .text(String(text.suffix(count)))
    }

    private func midFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 3 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        guard let start = toNumber(evaluate(args[1], context: context)).map({ Int($0) }),
              let count = toNumber(evaluate(args[2], context: context)).map({ Int($0) }),
              start >= 1, count >= 0 else {
            return .error(.value)
        }
        let startIndex = text.index(text.startIndex, offsetBy: min(start - 1, text.count))
        let endIndex = text.index(startIndex, offsetBy: min(count, text.distance(from: startIndex, to: text.endIndex)))
        return .text(String(text[startIndex..<endIndex]))
    }

    private func lenFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        return .number(Double(text.count))
    }

    private func trimFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        // Remove leading/trailing whitespace and collapse internal spaces
        let components = text.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        return .text(components.joined(separator: " "))
    }

    private func upperFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        return .text(toString(evaluate(args[0], context: context)).uppercased())
    }

    private func lowerFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        return .text(toString(evaluate(args[0], context: context)).lowercased())
    }

    private func properFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        return .text(text.capitalized)
    }

    private func substituteFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 3 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        let oldText = toString(evaluate(args[1], context: context))
        let newText = toString(evaluate(args[2], context: context))
        let instance = args.count >= 4 ? Int(toNumber(evaluate(args[3], context: context)) ?? 0) : 0

        if instance == 0 {
            return .text(text.replacingOccurrences(of: oldText, with: newText))
        } else {
            var count = 0
            var result = text
            var searchRange = result.startIndex..<result.endIndex
            while let range = result.range(of: oldText, range: searchRange) {
                count += 1
                if count == instance {
                    result.replaceSubrange(range, with: newText)
                    break
                }
                searchRange = range.upperBound..<result.endIndex
            }
            return .text(result)
        }
    }

    private func replaceFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 4 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        guard let start = toNumber(evaluate(args[1], context: context)).map({ Int($0) }),
              let count = toNumber(evaluate(args[2], context: context)).map({ Int($0) }),
              start >= 1, count >= 0 else {
            return .error(.value)
        }
        let newText = toString(evaluate(args[3], context: context))

        let startIndex = text.index(text.startIndex, offsetBy: min(start - 1, text.count))
        let endIndex = text.index(startIndex, offsetBy: min(count, text.distance(from: startIndex, to: text.endIndex)))
        var result = text
        result.replaceSubrange(startIndex..<endIndex, with: newText)
        return .text(result)
    }

    private func findFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let findText = toString(evaluate(args[0], context: context))
        let withinText = toString(evaluate(args[1], context: context))
        let startNum = args.count >= 3 ? Int(toNumber(evaluate(args[2], context: context)) ?? 1) : 1

        guard startNum >= 1 else { return .error(.value) }
        let searchStart = withinText.index(withinText.startIndex, offsetBy: min(startNum - 1, withinText.count))
        if let range = withinText.range(of: findText, range: searchStart..<withinText.endIndex) {
            return .number(Double(withinText.distance(from: withinText.startIndex, to: range.lowerBound) + 1))
        }
        return .error(.value)
    }

    private func searchFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let findText = toString(evaluate(args[0], context: context))
        let withinText = toString(evaluate(args[1], context: context))
        let startNum = args.count >= 3 ? Int(toNumber(evaluate(args[2], context: context)) ?? 1) : 1

        guard startNum >= 1 else { return .error(.value) }
        let searchStart = withinText.index(withinText.startIndex, offsetBy: min(startNum - 1, withinText.count))
        if let range = withinText.range(of: findText, options: .caseInsensitive, range: searchStart..<withinText.endIndex) {
            return .number(Double(withinText.distance(from: withinText.startIndex, to: range.lowerBound) + 1))
        }
        return .error(.value)
    }

    private func reptFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        guard let times = toNumber(evaluate(args[1], context: context)).map({ Int($0) }), times >= 0 else {
            return .error(.value)
        }
        return .text(String(repeating: text, count: times))
    }

    private func textFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        guard let num = toNumber(evaluate(args[0], context: context)) else {
            return .error(.value)
        }
        let format = toString(evaluate(args[1], context: context))
        // Simple format handling
        if format.contains("0") || format.contains("#") {
            let formatter = NumberFormatter()
            formatter.positiveFormat = format
            if let result = formatter.string(from: NSNumber(value: num)) {
                return .text(result)
            }
        }
        return .text(String(num))
    }

    private func valueFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let text = toString(evaluate(args[0], context: context))
        if let num = Double(text.trimmingCharacters(in: .whitespaces)) {
            return .number(num)
        }
        return .error(.value)
    }

    // MARK: - Logical Functions

    private func ifFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let condition = evaluate(args[0], context: context)
        let isTrue = toBool(condition)

        if isTrue {
            return evaluate(args[1], context: context)
        } else if args.count >= 3 {
            return evaluate(args[2], context: context)
        }
        return .bool(false)
    }

    private func andFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard !args.isEmpty else { return .error(.value) }
        for arg in args {
            if !toBool(evaluate(arg, context: context)) {
                return .bool(false)
            }
        }
        return .bool(true)
    }

    private func orFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard !args.isEmpty else { return .error(.value) }
        for arg in args {
            if toBool(evaluate(arg, context: context)) {
                return .bool(true)
            }
        }
        return .bool(false)
    }

    private func notFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        return .bool(!toBool(evaluate(args[0], context: context)))
    }

    private func iferrorFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let value = evaluate(args[0], context: context)
        if case .error = value {
            return evaluate(args[1], context: context)
        }
        return value
    }

    private func ifnaFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }
        let value = evaluate(args[0], context: context)
        if case .error(.notAvailable) = value {
            return evaluate(args[1], context: context)
        }
        return value
    }

    private func ifsFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        var i = 0
        while i + 1 < args.count {
            let condition = evaluate(args[i], context: context)
            if toBool(condition) {
                return evaluate(args[i + 1], context: context)
            }
            i += 2
        }
        return .error(.notAvailable)
    }

    // MARK: - Lookup Functions

    private func vlookupFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 3 else { return .error(.value) }

        let lookupValue = evaluate(args[0], context: context)
        guard case .rangeRef(let range) = args[1] else { return .error(.reference) }
        guard let colIndex = toNumber(evaluate(args[2], context: context)).map({ Int($0) }), colIndex >= 1 else {
            return .error(.value)
        }
        let exactMatch = args.count >= 4 ? !toBool(evaluate(args[3], context: context)) : false

        let tableData = context.getRange(range: range)

        for (rowIdx, row) in tableData.enumerated() {
            guard !row.isEmpty else { continue }
            let firstColVal = row[0]

            if exactMatch {
                if compare(firstColVal, lookupValue) == 0 {
                    if colIndex <= row.count {
                        return row[colIndex - 1]
                    }
                    return .error(.reference)
                }
            } else {
                // Approximate match - find largest value <= lookup value
                if compare(firstColVal, lookupValue) <= 0 {
                    // Check if next row is greater
                    let isLastMatch = rowIdx == tableData.count - 1 ||
                        compare(tableData[rowIdx + 1][0], lookupValue) > 0
                    if isLastMatch {
                        if colIndex <= row.count {
                            return row[colIndex - 1]
                        }
                        return .error(.reference)
                    }
                }
            }
        }

        return .error(.notAvailable)
    }

    private func hlookupFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 3 else { return .error(.value) }

        let lookupValue = evaluate(args[0], context: context)
        guard case .rangeRef(let range) = args[1] else { return .error(.reference) }
        guard let rowIndex = toNumber(evaluate(args[2], context: context)).map({ Int($0) }), rowIndex >= 1 else {
            return .error(.value)
        }
        let exactMatch = args.count >= 4 ? !toBool(evaluate(args[3], context: context)) : false

        let tableData = context.getRange(range: range)
        guard !tableData.isEmpty else { return .error(.notAvailable) }

        let firstRow = tableData[0]

        for (colIdx, cellVal) in firstRow.enumerated() {
            if exactMatch {
                if compare(cellVal, lookupValue) == 0 {
                    if rowIndex <= tableData.count {
                        return tableData[rowIndex - 1][colIdx]
                    }
                    return .error(.reference)
                }
            }
        }

        return .error(.notAvailable)
    }

    private func indexFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }

        guard case .rangeRef(let range) = args[0] else { return .error(.reference) }
        guard let rowNum = toNumber(evaluate(args[1], context: context)).map({ Int($0) }) else {
            return .error(.value)
        }
        let colNum = args.count >= 3 ? Int(toNumber(evaluate(args[2], context: context)) ?? 1) : 1

        let data = context.getRange(range: range)

        if rowNum == 0 {
            // Return entire column
            if colNum >= 1 && colNum <= (data.first?.count ?? 0) {
                return data.first?[colNum - 1] ?? .empty
            }
            return .error(.reference)
        }

        if rowNum >= 1 && rowNum <= data.count {
            let row = data[rowNum - 1]
            if colNum >= 1 && colNum <= row.count {
                return row[colNum - 1]
            }
        }

        return .error(.reference)
    }

    private func matchFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }

        let lookupValue = evaluate(args[0], context: context)
        guard case .rangeRef(let range) = args[1] else { return .error(.reference) }
        let matchType = args.count >= 3 ? Int(toNumber(evaluate(args[2], context: context)) ?? 1) : 1

        let data = context.getRange(range: range)
        let values = data.flatMap { $0 }

        switch matchType {
        case 0: // Exact match
            for (idx, val) in values.enumerated() {
                if compare(val, lookupValue) == 0 {
                    return .number(Double(idx + 1))
                }
            }
        case 1: // Largest value <= lookup (assumes ascending order)
            var lastMatch: Int?
            for (idx, val) in values.enumerated() {
                if compare(val, lookupValue) <= 0 {
                    lastMatch = idx
                } else {
                    break
                }
            }
            if let match = lastMatch {
                return .number(Double(match + 1))
            }
        case -1: // Smallest value >= lookup (assumes descending order)
            for (idx, val) in values.enumerated() {
                if compare(val, lookupValue) >= 0 {
                    return .number(Double(idx + 1))
                }
            }
        default:
            break
        }

        return .error(.notAvailable)
    }

    // MARK: - Conditional Functions

    private func sumifFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }

        guard case .rangeRef(let criteriaRange) = args[0] else { return .error(.reference) }
        let criteria = evaluate(args[1], context: context)
        let sumRange: RangeAddress
        if args.count >= 3, case .rangeRef(let sr) = args[2] {
            sumRange = sr
        } else {
            sumRange = criteriaRange
        }

        let criteriaData = context.getRange(range: criteriaRange)
        let sumData = context.getRange(range: sumRange)

        var sum: Double = 0
        for (rowIdx, row) in criteriaData.enumerated() {
            for (colIdx, val) in row.enumerated() {
                if matchesCriteria(val, criteria) {
                    if rowIdx < sumData.count && colIdx < sumData[rowIdx].count {
                        if let num = toNumber(sumData[rowIdx][colIdx]) {
                            sum += num
                        }
                    }
                }
            }
        }

        return .number(sum)
    }

    private func countifFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }

        guard case .rangeRef(let range) = args[0] else { return .error(.reference) }
        let criteria = evaluate(args[1], context: context)

        let data = context.getRange(range: range)
        var count = 0

        for row in data {
            for val in row {
                if matchesCriteria(val, criteria) {
                    count += 1
                }
            }
        }

        return .number(Double(count))
    }

    private func averageifFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 2 else { return .error(.value) }

        guard case .rangeRef(let criteriaRange) = args[0] else { return .error(.reference) }
        let criteria = evaluate(args[1], context: context)
        let avgRange: RangeAddress
        if args.count >= 3, case .rangeRef(let ar) = args[2] {
            avgRange = ar
        } else {
            avgRange = criteriaRange
        }

        let criteriaData = context.getRange(range: criteriaRange)
        let avgData = context.getRange(range: avgRange)

        var sum: Double = 0
        var count = 0
        for (rowIdx, row) in criteriaData.enumerated() {
            for (colIdx, val) in row.enumerated() {
                if matchesCriteria(val, criteria) {
                    if rowIdx < avgData.count && colIdx < avgData[rowIdx].count {
                        if let num = toNumber(avgData[rowIdx][colIdx]) {
                            sum += num
                            count += 1
                        }
                    }
                }
            }
        }

        if count == 0 { return .error(.divisionByZero) }
        return .number(sum / Double(count))
    }

    // MARK: - Date Functions

    private func yearFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .date(let d) = val {
            return .number(Double(Calendar.current.component(.year, from: d)))
        }
        return .error(.value)
    }

    private func monthFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .date(let d) = val {
            return .number(Double(Calendar.current.component(.month, from: d)))
        }
        return .error(.value)
    }

    private func dayFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .date(let d) = val {
            return .number(Double(Calendar.current.component(.day, from: d)))
        }
        return .error(.value)
    }

    private func dateFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 3 else { return .error(.value) }
        guard let year = toNumber(evaluate(args[0], context: context)).map({ Int($0) }),
              let month = toNumber(evaluate(args[1], context: context)).map({ Int($0) }),
              let day = toNumber(evaluate(args[2], context: context)).map({ Int($0) }) else {
            return .error(.value)
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day

        if let date = Calendar.current.date(from: components) {
            return .date(date)
        }
        return .error(.value)
    }

    // MARK: - Info Functions

    private func isblankFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .empty = val { return .bool(true) }
        return .bool(false)
    }

    private func iserrorFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .error = val { return .bool(true) }
        return .bool(false)
    }

    private func isnumberFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .number = val { return .bool(true) }
        return .bool(false)
    }

    private func istextFunction(_ args: [FormulaNode], context: FormulaContext) -> CellValue {
        guard args.count >= 1 else { return .error(.value) }
        let val = evaluate(args[0], context: context)
        if case .text = val { return .bool(true) }
        return .bool(false)
    }

    // MARK: - Helper Methods

    private func collectNumericValues(_ args: [FormulaNode], context: FormulaContext) -> [Double] {
        var result: [Double] = []
        for arg in args {
            let values = collectAllValues(arg, context: context)
            for val in values {
                if let num = toNumber(val) {
                    result.append(num)
                }
            }
        }
        return result
    }

    private func collectAllValues(_ node: FormulaNode, context: FormulaContext) -> [CellValue] {
        switch node {
        case .rangeRef(let range):
            return context.getRange(range: range).flatMap { $0 }
        case .sheetRangeRef(let sheet, let range):
            return context.getRange(range: range, sheet: sheet).flatMap { $0 }
        default:
            return [evaluate(node, context: context)]
        }
    }

    private func toNumber(_ value: CellValue) -> Double? {
        switch value {
        case .number(let n): return n
        case .bool(let b): return b ? 1 : 0
        case .empty: return 0
        case .text(let s):
            if let n = Double(s.trimmingCharacters(in: .whitespaces)) {
                return n
            }
            return nil
        case .date(let d):
            // Excel date serial number (days since 1900-01-01)
            let referenceDate = DateComponents(calendar: Calendar.current, year: 1899, month: 12, day: 30).date!
            return d.timeIntervalSince(referenceDate) / 86400
        case .error:
            return nil
        }
    }

    private func toString(_ value: CellValue) -> String {
        return value.displayString
    }

    private func toBool(_ value: CellValue) -> Bool {
        switch value {
        case .bool(let b): return b
        case .number(let n): return n != 0
        case .text(let s): return !s.isEmpty && s.uppercased() != "FALSE"
        case .empty: return false
        case .date: return true
        case .error: return false
        }
    }

    private func compare(_ left: CellValue, _ right: CellValue) -> Int {
        // Empty values sort first
        let leftEmpty = left == .empty
        let rightEmpty = right == .empty
        if leftEmpty && rightEmpty { return 0 }
        if leftEmpty { return -1 }
        if rightEmpty { return 1 }

        // Numbers sort before text
        if case .number(let ln) = left, case .number(let rn) = right {
            return ln < rn ? -1 : (ln > rn ? 1 : 0)
        }
        if case .text(let ls) = left, case .text(let rs) = right {
            return ls.localizedCompare(rs).rawValue
        }

        // Mixed comparison: convert to strings
        let ls = toString(left)
        let rs = toString(right)
        return ls.localizedCompare(rs).rawValue
    }

    private func matchesCriteria(_ value: CellValue, _ criteria: CellValue) -> Bool {
        let criteriaStr = toString(criteria)

        // Check for comparison operators in criteria string
        if criteriaStr.hasPrefix(">=") {
            let target = String(criteriaStr.dropFirst(2))
            if let targetNum = Double(target), let valNum = toNumber(value) {
                return valNum >= targetNum
            }
            return toString(value) >= target
        }
        if criteriaStr.hasPrefix("<=") {
            let target = String(criteriaStr.dropFirst(2))
            if let targetNum = Double(target), let valNum = toNumber(value) {
                return valNum <= targetNum
            }
            return toString(value) <= target
        }
        if criteriaStr.hasPrefix("<>") {
            let target = String(criteriaStr.dropFirst(2))
            return toString(value) != target
        }
        if criteriaStr.hasPrefix(">") {
            let target = String(criteriaStr.dropFirst(1))
            if let targetNum = Double(target), let valNum = toNumber(value) {
                return valNum > targetNum
            }
            return toString(value) > target
        }
        if criteriaStr.hasPrefix("<") {
            let target = String(criteriaStr.dropFirst(1))
            if let targetNum = Double(target), let valNum = toNumber(value) {
                return valNum < targetNum
            }
            return toString(value) < target
        }
        if criteriaStr.hasPrefix("=") {
            let target = String(criteriaStr.dropFirst(1))
            return toString(value) == target
        }

        // Wildcard matching
        if criteriaStr.contains("*") || criteriaStr.contains("?") {
            let regex = criteriaStr
                .replacingOccurrences(of: ".", with: "\\.")
                .replacingOccurrences(of: "*", with: ".*")
                .replacingOccurrences(of: "?", with: ".")
            if let pattern = try? NSRegularExpression(pattern: "^" + regex + "$", options: .caseInsensitive) {
                let valStr = toString(value)
                return pattern.firstMatch(in: valStr, range: NSRange(valStr.startIndex..., in: valStr)) != nil
            }
        }

        // Exact match
        return compare(value, criteria) == 0
    }
}
