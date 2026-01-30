import Foundation

/// Token types for formula parsing
public enum FormulaToken: Equatable, Sendable {
    case number(Double)
    case text(String)
    case bool(Bool)
    case cellRef(CellAddress)
    case rangeRef(RangeAddress)
    case sheetRef(String, CellAddress)
    case sheetRangeRef(String, RangeAddress)
    case function(String)
    case lparen
    case rparen
    case comma
    case colon
    case plus
    case minus
    case multiply
    case divide
    case power
    case percent
    case concat  // &
    case equals
    case notEquals
    case lessThan
    case greaterThan
    case lessOrEqual
    case greaterOrEqual
    case error(FormulaError)
}

/// Abstract syntax tree nodes for formulas
public indirect enum FormulaNode: Sendable {
    case literal(CellValue)
    case cellRef(CellAddress)
    case rangeRef(RangeAddress)
    case sheetCellRef(String, CellAddress)
    case sheetRangeRef(String, RangeAddress)
    case functionCall(String, [FormulaNode])
    case binaryOp(FormulaNode, String, FormulaNode)
    case unaryOp(String, FormulaNode)
    case error(FormulaError)
}

/// Parses Excel-style formulas into an AST
public final class FormulaParser: @unchecked Sendable {
    private var tokens: [FormulaToken] = []
    private var position: Int = 0

    public init() {}

    /// Parse a formula string (without leading =)
    public func parse(_ formula: String) -> FormulaNode {
        let trimmed = formula.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            return .literal(.empty)
        }

        tokens = tokenize(trimmed)
        position = 0

        guard !tokens.isEmpty else {
            return .literal(.empty)
        }

        // Check for tokenizer errors
        if case .error(let err) = tokens.first {
            return .error(err)
        }

        return parseExpression()
    }

    // MARK: - Tokenizer

    private func tokenize(_ formula: String) -> [FormulaToken] {
        var result: [FormulaToken] = []
        let chars = Array(formula)
        var i = 0

        while i < chars.count {
            let char = chars[i]

            // Skip whitespace
            if char.isWhitespace {
                i += 1
                continue
            }

            // Numbers
            if char.isNumber || (char == "." && i + 1 < chars.count && chars[i + 1].isNumber) {
                var numStr = ""
                while i < chars.count && (chars[i].isNumber || chars[i] == ".") {
                    numStr.append(chars[i])
                    i += 1
                }
                if let num = Double(numStr) {
                    result.append(.number(num))
                } else {
                    result.append(.error(.value))
                }
                continue
            }

            // String literals
            if char == "\"" {
                var str = ""
                i += 1
                while i < chars.count {
                    if chars[i] == "\"" {
                        if i + 1 < chars.count && chars[i + 1] == "\"" {
                            str.append("\"")
                            i += 2
                        } else {
                            i += 1
                            break
                        }
                    } else {
                        str.append(chars[i])
                        i += 1
                    }
                }
                result.append(.text(str))
                continue
            }

            // Operators and punctuation
            switch char {
            case "(":
                result.append(.lparen)
                i += 1
            case ")":
                result.append(.rparen)
                i += 1
            case ",":
                result.append(.comma)
                i += 1
            case ":":
                result.append(.colon)
                i += 1
            case "+":
                result.append(.plus)
                i += 1
            case "-":
                result.append(.minus)
                i += 1
            case "*":
                result.append(.multiply)
                i += 1
            case "/":
                result.append(.divide)
                i += 1
            case "^":
                result.append(.power)
                i += 1
            case "%":
                result.append(.percent)
                i += 1
            case "&":
                result.append(.concat)
                i += 1
            case "=":
                result.append(.equals)
                i += 1
            case "<":
                if i + 1 < chars.count && chars[i + 1] == ">" {
                    result.append(.notEquals)
                    i += 2
                } else if i + 1 < chars.count && chars[i + 1] == "=" {
                    result.append(.lessOrEqual)
                    i += 2
                } else {
                    result.append(.lessThan)
                    i += 1
                }
            case ">":
                if i + 1 < chars.count && chars[i + 1] == "=" {
                    result.append(.greaterOrEqual)
                    i += 2
                } else {
                    result.append(.greaterThan)
                    i += 1
                }
            default:
                // Identifiers: function names or cell references
                if char.isLetter || char == "_" || char == "$" || char == "!" {
                    var ident = ""
                    while i < chars.count {
                        let c = chars[i]
                        if c.isLetter || c.isNumber || c == "_" || c == "$" || c == "!" {
                            ident.append(c)
                            i += 1
                        } else {
                            break
                        }
                    }

                    let upper = ident.uppercased()

                    // Check for boolean
                    if upper == "TRUE" {
                        result.append(.bool(true))
                    } else if upper == "FALSE" {
                        result.append(.bool(false))
                    }
                    // Check for sheet reference (Sheet1!A1)
                    else if let exclamIndex = ident.firstIndex(of: "!") {
                        let sheetName = String(ident[..<exclamIndex])
                        let cellPart = String(ident[ident.index(after: exclamIndex)...])
                        if let addr = CellAddress(cellPart) {
                            result.append(.sheetRef(sheetName, addr))
                        } else {
                            result.append(.error(.reference))
                        }
                    }
                    // Check for cell reference
                    else if let addr = CellAddress(ident.replacingOccurrences(of: "$", with: "")) {
                        result.append(.cellRef(addr))
                    }
                    // Must be a function name
                    else {
                        result.append(.function(upper))
                    }
                } else {
                    // Unknown character
                    i += 1
                }
            }
        }

        return result
    }

    // MARK: - Parser (Recursive Descent)

    private var currentToken: FormulaToken? {
        guard position < tokens.count else { return nil }
        return tokens[position]
    }

    private func advance() {
        position += 1
    }

    private func parseExpression() -> FormulaNode {
        return parseComparison()
    }

    private func parseComparison() -> FormulaNode {
        var left = parseConcat()

        while let token = currentToken {
            let op: String
            switch token {
            case .equals: op = "="
            case .notEquals: op = "<>"
            case .lessThan: op = "<"
            case .greaterThan: op = ">"
            case .lessOrEqual: op = "<="
            case .greaterOrEqual: op = ">="
            default: return left
            }
            advance()
            let right = parseConcat()
            left = .binaryOp(left, op, right)
        }

        return left
    }

    private func parseConcat() -> FormulaNode {
        var left = parseAdditive()

        while currentToken == .concat {
            advance()
            let right = parseAdditive()
            left = .binaryOp(left, "&", right)
        }

        return left
    }

    private func parseAdditive() -> FormulaNode {
        var left = parseMultiplicative()

        while let token = currentToken {
            let op: String
            switch token {
            case .plus: op = "+"
            case .minus: op = "-"
            default: return left
            }
            advance()
            let right = parseMultiplicative()
            left = .binaryOp(left, op, right)
        }

        return left
    }

    private func parseMultiplicative() -> FormulaNode {
        var left = parsePower()

        while let token = currentToken {
            let op: String
            switch token {
            case .multiply: op = "*"
            case .divide: op = "/"
            default: return left
            }
            advance()
            let right = parsePower()
            left = .binaryOp(left, op, right)
        }

        return left
    }

    private func parsePower() -> FormulaNode {
        var left = parseUnary()

        while currentToken == .power {
            advance()
            let right = parseUnary()
            left = .binaryOp(left, "^", right)
        }

        return left
    }

    private func parseUnary() -> FormulaNode {
        if currentToken == .minus {
            advance()
            let operand = parsePostfix()
            return .unaryOp("-", operand)
        } else if currentToken == .plus {
            advance()
            return parsePostfix()
        }
        return parsePostfix()
    }

    private func parsePostfix() -> FormulaNode {
        var node = parsePrimary()

        while currentToken == .percent {
            advance()
            node = .binaryOp(node, "/", .literal(.number(100)))
        }

        return node
    }

    private func parsePrimary() -> FormulaNode {
        guard let token = currentToken else {
            return .error(.value)
        }

        switch token {
        case .number(let n):
            advance()
            return .literal(.number(n))

        case .text(let s):
            advance()
            return .literal(.text(s))

        case .bool(let b):
            advance()
            return .literal(.bool(b))

        case .error(let e):
            advance()
            return .error(e)

        case .cellRef(let addr):
            advance()
            // Check for range (A1:B2)
            if currentToken == .colon {
                advance()
                if case .cellRef(let endAddr) = currentToken {
                    advance()
                    return .rangeRef(RangeAddress(start: addr, end: endAddr))
                }
                return .error(.reference)
            }
            return .cellRef(addr)

        case .sheetRef(let sheet, let addr):
            advance()
            // Check for range
            if currentToken == .colon {
                advance()
                if case .cellRef(let endAddr) = currentToken {
                    advance()
                    return .sheetRangeRef(sheet, RangeAddress(start: addr, end: endAddr))
                }
                return .error(.reference)
            }
            return .sheetCellRef(sheet, addr)

        case .function(let name):
            advance()
            return parseFunctionCall(name)

        case .lparen:
            advance()
            let expr = parseExpression()
            if currentToken == .rparen {
                advance()
            }
            return expr

        default:
            return .error(.value)
        }
    }

    private func parseFunctionCall(_ name: String) -> FormulaNode {
        guard currentToken == .lparen else {
            return .error(.name)
        }
        advance()

        var args: [FormulaNode] = []

        if currentToken != .rparen {
            args.append(parseExpression())

            while currentToken == .comma {
                advance()
                args.append(parseExpression())
            }
        }

        if currentToken == .rparen {
            advance()
        }

        return .functionCall(name, args)
    }
}

// MARK: - Formula Reference Adjustment

/// Adjusts cell references in a formula when copying/pasting
/// - Parameters:
///   - formula: The original formula string (with or without leading =)
///   - rowDelta: Number of rows to shift (positive = down, negative = up)
///   - colDelta: Number of columns to shift (positive = right, negative = left)
/// - Returns: The adjusted formula string
public func adjustFormulaReferences(_ formula: String, rowDelta: Int, colDelta: Int) -> String {
    guard rowDelta != 0 || colDelta != 0 else { return formula }

    var result = formula
    let hasEquals = formula.hasPrefix("=")
    let formulaBody = hasEquals ? String(formula.dropFirst()) : formula

    // Pattern matches cell references with optional $ for absolute refs
    // Captures: full match, optional $, column, optional $, row
    let pattern = #"(\$?)([A-Z]+)(\$?)(\d+)"#

    guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
        return formula
    }

    let nsFormula = formulaBody as NSString
    let matches = regex.matches(in: formulaBody, options: [], range: NSRange(location: 0, length: nsFormula.length))

    // Process matches in reverse order to preserve positions
    for match in matches.reversed() {
        let fullRange = match.range
        let colAbsolute = nsFormula.substring(with: match.range(at: 1)) == "$"
        let colLetters = nsFormula.substring(with: match.range(at: 2))
        let rowAbsolute = nsFormula.substring(with: match.range(at: 3)) == "$"
        let rowDigits = nsFormula.substring(with: match.range(at: 4))

        guard let rowNum = Int(rowDigits) else { continue }

        // Calculate new column (only if not absolute)
        var newCol = columnIndex(from: colLetters)
        if !colAbsolute {
            newCol = max(0, newCol + colDelta)
        }

        // Calculate new row (only if not absolute)
        var newRow = rowNum
        if !rowAbsolute {
            newRow = max(1, rowNum + rowDelta)  // Rows in A1 notation are 1-based
        }

        // Build new reference
        var newRef = ""
        if colAbsolute { newRef += "$" }
        newRef += columnLetters(from: newCol)
        if rowAbsolute { newRef += "$" }
        newRef += String(newRow)

        // Replace in formula
        let startIndex = result.index(result.startIndex, offsetBy: (hasEquals ? 1 : 0) + fullRange.location)
        let endIndex = result.index(startIndex, offsetBy: fullRange.length)
        result.replaceSubrange(startIndex..<endIndex, with: newRef)
    }

    return result
}

/// Convert column letters (A, B, ..., Z, AA, AB, ...) to 0-based index
private func columnIndex(from letters: String) -> Int {
    var index = 0
    for char in letters.uppercased() {
        guard let value = char.asciiValue, value >= 65, value <= 90 else { continue }
        index = index * 26 + Int(value - 64)
    }
    return index - 1  // Convert to 0-based
}

/// Convert 0-based column index to letters (A, B, ..., Z, AA, AB, ...)
private func columnLetters(from index: Int) -> String {
    var result = ""
    var col = index + 1  // Convert to 1-based
    while col > 0 {
        let rem = (col - 1) % 26
        result = String(UnicodeScalar(65 + rem)!) + result
        col = (col - 1) / 26
    }
    return result
}
