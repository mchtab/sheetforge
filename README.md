# SheetForge

A native macOS spreadsheet editor that supports XLSX multi-sheet read/write, CSV/TSV import/export, live formula recalculation, and Clean Mode for data transformation.

## Features

- **XLSX Support**: Open and save multi-sheet XLSX files with formulas preserved
- **CSV/TSV Support**: Import and export CSV/TSV files (values only)
- **Formula Engine**: Live recalculation with Excel-compatible functions
- **Clean Mode**: Data transformation with preview and single-undo apply
- **Native macOS UI**: Fast AppKit grid with SwiftUI panels

## Requirements

- macOS 14.0 or later
- Xcode 15.0 or later

## Building

1. Open `SheetForge.xcodeproj` in Xcode
2. Select the SheetForge scheme
3. Build and run (⌘R)

Or build from command line:

```bash
xcodebuild -project SheetForge.xcodeproj -scheme SheetForge -configuration Debug build
```

## Project Structure

```
SheetForge/
├── SheetForge.xcodeproj     # Xcode project
├── SheetForge/              # Main app target
│   ├── SheetForgeApp.swift
│   ├── SheetForgeDocument.swift
│   └── ContentView.swift
└── Packages/
    ├── SheetForgeCore/      # Data model & operations
    ├── SheetForgeIO/        # File I/O (XLSX, CSV, TSV)
    └── SheetForgeUI/        # UI components
```

## Supported Functions (v1)

- **Math**: SUM, AVERAGE, MIN, MAX, ROUND
- **Logic**: IF, AND, OR, NOT
- **Text**: CONCAT, LEFT, RIGHT, MID, LEN, TRIM
- **Counting**: COUNT, COUNTA
- **Date**: TODAY, DATE

## Keyboard Shortcuts

- `⌘F` - Find/Replace
- `⌘Z` - Undo
- `⇧⌘Z` - Redo
- `⌘C` - Copy
- `⌘V` - Paste
- `Return` - Edit cell
- `Tab` - Move to next cell
- Arrow keys - Navigate

## License

MIT
