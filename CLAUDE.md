# SheetForge

A native macOS spreadsheet editor built with SwiftUI and AppKit.

## Project Structure

```
SheetForge/
├── SheetForge.xcodeproj          # Xcode project
├── SheetForge/                   # Main app target
│   ├── SheetForgeApp.swift       # App entry point with menus
│   ├── SheetForgeDocument.swift  # FileDocument for xlsx/csv/tsv
│   ├── ContentView.swift         # Main view with toolbar, grid, sheet tabs
│   └── Assets.xcassets/          # App icons
└── Packages/
    ├── SheetForgeCore/           # Core data models
    │   └── Sources/
    │       ├── Workbook.swift    # Multi-sheet workbook
    │       ├── Sheet.swift       # Single sheet with sparse storage
    │       ├── CellAddress.swift # Column/row addressing (A1 notation)
    │       ├── RangeAddress.swift
    │       ├── CellSelection.swift
    │       ├── FormulaParser.swift    # Tokenizer and AST parser
    │       ├── FormulaEvaluator.swift # 50+ Excel functions
    │       ├── CalcEngine.swift       # Dependency tracking, recalculation
    │       ├── CleanMode.swift        # Data cleaning rules
    │       └── Operations/       # Undo/redo operations
    ├── SheetForgeIO/             # File I/O (xlsx via CoreXLSX, csv, tsv)
    └── SheetForgeUI/             # UI components
        └── Sources/
            ├── SpreadsheetDocument.swift  # ObservableObject state
            ├── SpreadsheetGridView.swift  # AppKit grid (NSView)
            ├── SheetTabBar.swift          # Sheet tabs
            ├── FindReplacePanel.swift
            └── CleanModePanel.swift
```

## Key Technical Details

### Grid View Architecture
- `SpreadsheetGridView` is an NSView containing an NSScrollView
- `GridContentView` (inner class) is the documentView that handles drawing
- `CellTextField` (inner class) intercepts Enter/Tab/Escape for Excel-like editing
- Single-click selects, typing starts editing, Enter commits and moves down

### Formula Engine
- `FormulaParser` tokenizes and builds AST from formula strings
- `FormulaEvaluator` implements 50+ functions (SUM, AVERAGE, VLOOKUP, IF, etc.)
- `CalcEngine` tracks dependencies and handles recalculation order
- Circular reference detection included

### File Formats
- Native: .xlsx (via CoreXLSX dependency)
- Import/Export: .csv, .tsv

### Dependencies (Swift Package Manager)
- CoreXLSX - Excel file reading/writing
- XMLCoder - XML parsing for xlsx
- ZIPFoundation - ZIP handling for xlsx

## Build Commands

```bash
# Build
xcodebuild -project SheetForge.xcodeproj -scheme SheetForge -configuration Debug build

# Run
open /Users/michael/Library/Developer/Xcode/DerivedData/SheetForge-*/Build/Products/Debug/SheetForge.app

# Kill running instance
pkill -x SheetForge
```

## Current State

Working features:
- Open/save xlsx, csv, tsv files
- Multi-sheet support with tab bar
- Excel-like cell editing (click to select, type to edit, Enter/Tab to commit)
- Formula evaluation with cell references
- Copy/paste with tab-separated values
- Insert/delete rows and columns
- Sort ascending/descending
- Find and replace
- Clean mode (data cleaning rules)
- Undo/redo

## Known Patterns

### Notification-based menu actions
Menu items post notifications, ContentView subscribes and dispatches to `ContentViewActions`:
```swift
.onReceive(NotificationCenter.default.publisher(for: .insertRowAction)) { _ in
    ContentViewActions.handleInsertRow(...)
}
```

### Document synchronization
`SpreadsheetDocument` (ObservableObject) holds working state, syncs back to `SheetForgeDocument` (FileDocument):
```swift
document.workbook = spreadsheetDocument.workbook
```
