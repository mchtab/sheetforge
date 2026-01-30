import SwiftUI
import SheetForgeCore

// Notification names for find actions
public extension Notification.Name {
    static let findNextAction = Notification.Name("findNextAction")
    static let findPreviousAction = Notification.Name("findPreviousAction")
}

/// Find and Replace panel
public struct FindReplacePanel: View {
    @ObservedObject var document: SpreadsheetDocument
    @Binding var isPresented: Bool

    @State private var searchText: String = ""
    @State private var replaceText: String = ""
    @State private var matchCase: Bool = false
    @State private var matchWholeCell: Bool = false
    @State private var searchInSelection: Bool = false
    @State private var showReplace: Bool = false

    @State private var currentMatchIndex: Int = 0
    @State private var matches: [CellAddress] = []
    @State private var selectionRangeForSearch: RangeAddress?  // Captured when "In Selection" enabled

    public init(document: SpreadsheetDocument, isPresented: Binding<Bool>) {
        self.document = document
        self._isPresented = isPresented
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(showReplace ? "Find & Replace" : "Find")
                    .font(.headline)
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.borderless)
            }

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Find", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        performSearch()
                    }

                if !matches.isEmpty {
                    Text("\(currentMatchIndex + 1) of \(matches.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 60)
                }

                Button(action: findPrevious) {
                    Image(systemName: "chevron.up")
                }
                .disabled(matches.isEmpty)

                Button(action: findNext) {
                    Image(systemName: "chevron.down")
                }
                .disabled(matches.isEmpty)
            }

            if showReplace {
                HStack {
                    Image(systemName: "arrow.triangle.swap")
                        .foregroundColor(.secondary)
                    TextField("Replace with", text: $replaceText)
                        .textFieldStyle(.roundedBorder)

                    Button("Replace") {
                        replaceCurrent()
                    }
                    .disabled(matches.isEmpty)

                    Button("Replace All") {
                        replaceAll()
                    }
                    .disabled(matches.isEmpty)
                }
            }

            HStack {
                Toggle("Match case", isOn: $matchCase)
                    .toggleStyle(.checkbox)
                Toggle("Match whole cell", isOn: $matchWholeCell)
                    .toggleStyle(.checkbox)
                Toggle("In Selection", isOn: $searchInSelection)
                    .toggleStyle(.checkbox)
                    .onChange(of: searchInSelection) { _, newValue in
                        if newValue {
                            // Capture current selection range when enabling
                            selectionRangeForSearch = document.selection.range
                        } else {
                            selectionRangeForSearch = nil
                        }
                        performSearch()
                    }
                Spacer()
                Button(showReplace ? "Find Only" : "Replace...") {
                    showReplace.toggle()
                }
                .buttonStyle(.link)
            }
            .font(.caption)
        }
        .padding()
        .frame(width: 400)
        .background(Color(NSColor.windowBackgroundColor))
        .cornerRadius(8)
        .shadow(radius: 4)
        .onChange(of: searchText) { _, _ in
            performSearch()
        }
        .onChange(of: matchCase) { _, _ in
            performSearch()
        }
        .onChange(of: matchWholeCell) { _, _ in
            performSearch()
        }
        .onChange(of: isPresented) { _, newValue in
            if !newValue {
                clearSearch()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .findNextAction)) { _ in
            findNext()
        }
        .onReceive(NotificationCenter.default.publisher(for: .findPreviousAction)) { _ in
            findPrevious()
        }
    }

    private func performSearch() {
        matches = []
        currentMatchIndex = 0

        guard !searchText.isEmpty, let sheet = document.activeSheet else {
            // Clear document matches when search is empty
            document.searchMatches = []
            document.currentSearchMatchIndex = -1
            return
        }

        let searchLower = matchCase ? searchText : searchText.lowercased()

        // Determine search range
        let searchRange: RangeAddress?
        if searchInSelection, let range = selectionRangeForSearch {
            searchRange = range
        } else {
            searchRange = nil  // Search entire sheet
        }

        for (rowIndex, row) in sheet.cells.enumerated() {
            // Skip rows outside selection range if searching in selection
            if let range = searchRange {
                if rowIndex < range.start.row || rowIndex > range.end.row {
                    continue
                }
            }

            for (colIndex, cell) in row.enumerated() {
                // Skip columns outside selection range if searching in selection
                if let range = searchRange {
                    if colIndex < range.start.column || colIndex > range.end.column {
                        continue
                    }
                }

                let cellValue = matchCase ? cell : cell.lowercased()
                let isMatch: Bool

                if matchWholeCell {
                    isMatch = cellValue == searchLower
                } else {
                    isMatch = cellValue.contains(searchLower)
                }

                if isMatch {
                    matches.append(CellAddress(column: colIndex, row: rowIndex))
                }
            }
        }

        // Sync with document for grid highlighting
        document.searchMatches = matches
        document.currentSearchMatchIndex = matches.isEmpty ? -1 : 0

        if !matches.isEmpty {
            selectMatch(at: 0)
        }
    }

    func findNext() {
        guard !matches.isEmpty else { return }
        currentMatchIndex = (currentMatchIndex + 1) % matches.count
        document.currentSearchMatchIndex = currentMatchIndex
        selectMatch(at: currentMatchIndex)
    }

    func findPrevious() {
        guard !matches.isEmpty else { return }
        currentMatchIndex = (currentMatchIndex - 1 + matches.count) % matches.count
        document.currentSearchMatchIndex = currentMatchIndex
        selectMatch(at: currentMatchIndex)
    }

    private func selectMatch(at index: Int) {
        guard index < matches.count else { return }
        let address = matches[index]
        document.selection = CellSelection(anchor: address)
    }

    /// Clear search state when panel is dismissed
    func clearSearch() {
        document.searchMatches = []
        document.currentSearchMatchIndex = -1
    }

    private func replaceCurrent() {
        guard currentMatchIndex < matches.count, let sheet = document.activeSheet else { return }

        let address = matches[currentMatchIndex]
        let currentValue = sheet.cell(at: address)
        let newValue: String

        if matchWholeCell {
            newValue = replaceText
        } else {
            if matchCase {
                newValue = currentValue.replacingOccurrences(of: searchText, with: replaceText)
            } else {
                newValue = currentValue.replacingOccurrences(
                    of: searchText,
                    with: replaceText,
                    options: .caseInsensitive
                )
            }
        }

        document.setCell(at: address, value: newValue)
        performSearch()
    }

    private func replaceAll() {
        guard let sheet = document.activeSheet else { return }

        // Build all replacements
        var replacements: [(CellAddress, String)] = []

        for address in matches {
            let currentValue = sheet.cell(at: address)
            let newValue: String

            if matchWholeCell {
                newValue = replaceText
            } else {
                if matchCase {
                    newValue = currentValue.replacingOccurrences(of: searchText, with: replaceText)
                } else {
                    newValue = currentValue.replacingOccurrences(
                        of: searchText,
                        with: replaceText,
                        options: .caseInsensitive
                    )
                }
            }

            replacements.append((address, newValue))
        }

        // Apply all replacements
        for (address, value) in replacements {
            document.setCell(at: address, value: value)
        }

        performSearch()
    }
}
