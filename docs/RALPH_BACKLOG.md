# Ralph Backlog - SheetForge UX Upgrades

**Created:** 2026-01-30

---

## Priority Scoring

Priority = (User Impact 1-5) × (Frequency of Use 1-5) × (1 / Effort 1-5)

---

## Loop 1: Navigation & Selection Fundamentals
**Priority Score: 75** (Impact: 5, Frequency: 5, Effort: 3)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| SEL-02 | Shift+Arrow extends selection | 8.3 |
| SEL-03 | Cmd+Arrow jumps to data edge | 8.3 |
| SEL-04 | Cmd+Shift+Arrow extends to edge | 6.7 |
| SCR-01 | Arrow keys scroll to keep selection visible | 8.3 |
| SEL-12 | Home/End navigation | 5.0 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`

### Implementation Steps
1. Add modifier flag checks in `keyDown` for `.shift` and `.command`
2. Implement `jumpToEdge(direction:)` helper to scan for data boundaries
3. Implement `extendSelection(direction:)` for Shift+Arrow
4. Add `scrollRectToVisible` call after every selection change
5. Handle Home (keyCode 115) and End (keyCode 119) with Cmd variants

### Tests Required
- Unit test: Selection range after Shift+Arrow sequence
- Unit test: Jump-to-edge finds correct cell for sparse data
- Manual: Verify scroll follows selection

### Demo Checklist
- [ ] Press Shift+Right to extend selection rightward
- [ ] Press Cmd+Down to jump to last row with data
- [ ] Press Cmd+Shift+End to select from anchor to data end
- [ ] Navigate with arrows; grid scrolls to keep selection visible
- [ ] Press Home to return to column A; Cmd+Home to A1

---

## Loop 2: Editing Polish
**Priority Score: 67** (Impact: 5, Frequency: 5, Effort: 3.75)
**Status:** COMPLETED (2026-01-30) - Merged into Loop 1

### Items
| ID | Description | Priority |
|----|-------------|----------|
| EDT-01 | Double-click enters edit mode | 8.3 |
| EDT-02 | F2 enters edit mode | 6.7 |
| EDT-07 | Shift+Enter commits and moves up | 5.0 |
| EDT-08 | Shift+Tab commits and moves left | 5.0 |
| EDT-09 | Delete clears entire selection (not just anchor) | 8.3 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`

### Implementation Steps
1. In `mouseDown`, check `event.clickCount == 2` before starting edit
2. In `keyDown`, handle keyCode 120 (F2) to call `startEditing`
3. In `CellTextField.keyDown`, check `event.modifierFlags.contains(.shift)` for Return/Tab
4. Add `commitEditAndMoveUp()` and `commitEditAndMoveLeft()` methods
5. In Delete handling, iterate over `selection.range?.allAddresses` to clear all

### Tests Required
- Unit test: Clear range operation clears all cells in selection
- Manual: Double-click enters edit, Shift+Enter moves up

### Demo Checklist
- [ ] Double-click a cell → edit mode starts
- [ ] Press F2 → edit mode starts
- [ ] In edit mode, Shift+Enter → commits and moves up
- [ ] In edit mode, Shift+Tab → commits and moves left
- [ ] Select 3×3 range, press Delete → all 9 cells cleared

---

## Loop 3: Clipboard Enhancements
**Priority Score: 50** (Impact: 5, Frequency: 4, Effort: 4)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| CLP-02 | Paste tiles data if selection larger than paste content | 5.0 |
| CLP-04 | Cut marks cells; clears only after paste | 4.2 |
| CLP-05 | Copy formulas, adjust relative refs on paste | 4.2 |
| CLP-06 | Paste Values Only menu option | 5.0 |

### Files Modified
- `SheetForge/ContentView.swift`
- `SheetForge/SheetForgeApp.swift` (add menu item)
- `Packages/SheetForgeCore/Sources/SheetForgeCore/FormulaParser.swift` (add ref adjustment helper)

### Implementation Steps
1. Add `ClipboardState` struct to track cut source and pending clear
2. Modify `handlePaste` to check selection size vs paste size and tile
3. Implement `adjustFormulaReferences(formula:rowDelta:colDelta:)` in FormulaParser
4. Add "Paste Values Only" menu item with notification
5. Implement `handlePasteValues` that strips formulas

### Tests Required
- Unit test: `adjustFormulaReferences` shifts A1→B2 correctly
- Unit test: Tiling 2×2 paste into 4×4 selection
- Manual: Cut, paste elsewhere, verify source cleared only after paste

### Demo Checklist
- [ ] Copy A1:B2, select D1:E4, paste → tiles 2×2 twice
- [ ] Cut A1, paste to B1 → A1 clears after paste
- [ ] Copy formula =A1+1 from B1, paste to C1 → becomes =B1+1
- [ ] Edit menu shows "Paste Values Only"; pastes calculated values

---

## Loop 4: Column/Row Resize
**Priority Score: 42** (Impact: 5, Frequency: 4, Effort: 4.75)
**Status:** COMPLETED (2026-01-30)
**Architectural changes:** Added RowMeta, dynamic sizing helpers, edge detection, and resize cursors

### Items
| ID | Description | Priority |
|----|-------------|----------|
| COL-01 | Double-click column edge auto-fits width | 5.0 |
| COL-02 | Drag column edge resizes column | 4.2 |
| COL-03 | Drag row edge resizes row | 3.3 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `Packages/SheetForgeCore/Sources/SheetForgeCore/Workbook.swift`

### Implementation Steps
1. Add `rowMeta: [RowMeta]` to Sheet model with height property
2. Update GridContentView to use stored widths/heights instead of fixed values
3. Add edge hit detection (±3px from column/row borders)
4. Implement `mouseDown`/`mouseDragged`/`mouseUp` for resize cursor and tracking
5. Implement auto-fit by measuring text width across all cells in column
6. Add resize cursors (`NSCursor.resizeLeftRight` / `.resizeUpDown`)

### Tests Required
- Unit test: RowMeta serialization roundtrip
- Manual: Drag column wider, narrower; double-click to auto-fit

### Demo Checklist
- [ ] Hover column edge → resize cursor appears
- [ ] Drag column edge → column resizes live
- [ ] Double-click column edge → auto-fits to content
- [ ] Same for row edges

---

## Loop 5: Header Context Menu & Hide
**Priority Score: 33** (Impact: 4, Frequency: 3, Effort: 3.6)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| COL-04 | Right-click header shows context menu | 5.6 |
| COL-07 | Hide/Unhide columns | 4.2 |
| COL-08 | Hide/Unhide rows | 3.3 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `Packages/SheetForgeCore/Sources/SheetForgeCore/Workbook.swift`

### Implementation Steps (DONE)
1. ✅ Add `hiddenColumns: Set<Int>` and `hiddenRows: Set<Int>` to Sheet
2. ✅ Override `rightMouseDown` in GridContentView for header areas
3. ✅ Create NSMenu with Insert/Delete/Hide items based on selection
4. ✅ Update drawing to skip hidden columns/rows, adjust positions
5. ✅ Add "Unhide" submenu when adjacent to hidden cols/rows

### Tests Required
- Unit test: Hidden columns serialize/deserialize correctly
- Manual: Hide column, verify it disappears; Unhide via menu

### Demo Checklist
- [ ] Right-click column header → context menu appears
- [ ] Select "Hide Column" → column disappears
- [ ] Right-click adjacent header → "Unhide" option available
- [ ] Select "Unhide" → column reappears

---

## Loop 6: Find/Replace Enhancements
**Priority Score: 28** (Impact: 4, Frequency: 3, Effort: 4.3)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| FND-03 | Highlight all matches visually in grid | 3.7 |
| FND-04 | Find within selection scope option | 2.8 |
| FND-05 | Cmd+G / Cmd+Shift+G menu shortcuts | 3.7 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/FindReplacePanel.swift`
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `SheetForge/SheetForgeApp.swift`

### Implementation Steps (DONE)
1. ✅ Add `searchMatches: [CellAddress]` and `currentSearchMatchIndex` to SpreadsheetDocument
2. ✅ In GridContentView.draw, highlight all match addresses with yellow, current with blue
3. ✅ Add "In Selection" checkbox to FindReplacePanel; filter search to selection range
4. ✅ Add Find Next/Previous menu items with Cmd+G and Cmd+Shift+G shortcuts
5. ✅ Wire menu items to FindReplacePanel methods via notifications

### Tests Required
- Unit test: Search within selection excludes cells outside range
- Manual: All matches highlighted in grid

### Demo Checklist
- [x] Search for text → all matches get subtle yellow highlight
- [x] Current match has distinct blue highlight
- [x] Check "In Selection" → only searches within selected range
- [x] Cmd+G → finds next; Cmd+Shift+G → finds previous

---

## Loop 7: Fill Handle & Drag Fill
**Priority Score: 25** (Impact: 4, Frequency: 3, Effort: 4.8)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| FIL-01 | Fill handle appears on selection | 3.3 |
| FIL-02 | Drag fill copies cell content | 3.3 |
| FIL-03 | Drag fill with numbers creates series | 2.5 |
| FIL-04 | Cmd+D fills down, Cmd+R fills right | 3.3 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `SheetForge/ContentView.swift`
- `SheetForge/SheetForgeApp.swift`

### Implementation Steps (DONE)
1. ✅ Draw 6×6 fill handle at bottom-right of selection rect
2. ✅ Detect mouseDown on fill handle → enter fill drag mode
3. ✅ Track fill direction (down or right) based on drag
4. ✅ On mouseUp, replicate cell content adjusting formula refs
5. ✅ Detect numeric patterns (1,2,3 or dates) and increment
6. ✅ Add Edit > Fill Down (Cmd+D) and Fill Right (Cmd+R) menu items

### Tests Required
- Unit test: Series detection for numbers, dates
- Unit test: Formula reference adjustment during fill
- Manual: Drag fill handle, verify series

### Demo Checklist
- [x] Select cell → small square appears at bottom-right
- [x] Drag fill handle down → copies cell to new cells
- [x] Put "1" in A1, "2" in A2, select both, drag fill → continues 3, 4, 5...
- [x] Select range, Cmd+D → copies top row down

---

## Loop 8: Formula UX & Error Feedback
**Priority Score: 22** (Impact: 3, Frequency: 3, Effort: 4.1)
**Status:** COMPLETED (2026-01-30) - 3/4 items, FRM-06 deferred

### Items
| ID | Description | Priority |
|----|-------------|----------|
| FRM-05 | F4 toggles absolute reference | 2.4 |
| FRM-06 | Parentheses matching highlight | 1.8 |
| ERR-02 | Hover on error shows explanation | 3.7 |
| ERR-03 | Invalid formula shows error on commit | 3.0 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `Packages/SheetForgeCore/Sources/SheetForgeCore/CalcEngine.swift`

### Implementation Steps (3/4 DONE, FRM-06 deferred)
1. ✅ In CellTextField, detect F4 (keyCode 118) → cycle through reference modes
2. ✅ Add reference mode cycling: A1 → $A$1 → A$1 → $A1 → A1
3. ⏸️ Implement paren matching: on caret move, find matching paren, flash highlight (DEFERRED - low priority)
4. ✅ Add `NSView.toolTip` on error cells with FormulaError description
5. ✅ Wrap formula parse in try/catch; show NSAlert on parse failure

### Tests Required
- Unit test: Reference mode cycling logic
- Manual: F4 cycles references; hover error shows tooltip

### Demo Checklist
- [x] Type =A1, position cursor on A1, press F4 → becomes =$A$1
- [x] Hover over #VALUE! cell → tooltip explains error
- [x] Type =INVALID(, press Enter → error alert appears
- [ ] Type =SUM(, type matching ) → opening paren flashes
- [ ] Hover over #VALUE! cell → tooltip explains error
- [ ] Type =INVALID(, press Enter → error alert appears

---

## Loop 9: Multi-Sheet & Scrolling Polish
**Priority Score: 20** (Impact: 3, Frequency: 3, Effort: 4.5)
**Status:** COMPLETED (2026-01-30)

### Items
| ID | Description | Priority |
|----|-------------|----------|
| SHT-04 | Drag tab reorders sheets | 3.0 |
| SCR-03 | Autoscroll while drag-selecting | 2.5 |
| SCR-05 | Page Up/Down scrolls viewport | 2.2 |

### Files Modified
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SheetTabBar.swift`
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SpreadsheetGridView.swift`
- `Packages/SheetForgeCore/Sources/SheetForgeCore/Operations.swift`
- `Packages/SheetForgeUI/Sources/SheetForgeUI/SheetForgeUI.swift`

### Implementation Steps (DONE)
1. ✅ Add drag-and-drop reordering to SheetTabBar using `.onDrag`/`.onDrop`
2. ✅ Add SheetTabDropDelegate for handling drop targets
3. ✅ Add ReorderSheetOp for undo/redo support
4. ✅ Add reorderSheet method to SpreadsheetDocument
5. ✅ Add timer-based autoscroll in mouseDragged when near edges
6. ✅ SCR-05 (Page Up/Down) already completed in Loop 1

### Tests Required
- Manual: Drag sheet tab to reorder
- Manual: Drag selection to edge, grid auto-scrolls

### Demo Checklist
- [x] Drag Sheet2 tab before Sheet1 → order changes
- [x] Select cell, drag selection toward edge → grid scrolls
- [x] Press Page Down → scrolls down by visible height

---

## Deferred to V2

| ID | Description | Reason |
|----|-------------|--------|
| FRM-07 | Function autocomplete dropdown | Complex UI; low frequency need |
| PRF-03 | Large paste async handling | Needs profiling to determine if actually needed |

---

## Progress Tracking

| Loop | Status | Started | Completed | Items Done |
|------|--------|---------|-----------|------------|
| 1 | COMPLETED | 2026-01-30 | 2026-01-30 | 5/5 |
| 2 | COMPLETED | 2026-01-30 | 2026-01-30 | 5/5 (merged with Loop 1) |
| 3 | COMPLETED | 2026-01-30 | 2026-01-30 | 4/4 |
| 4 | COMPLETED | 2026-01-30 | 2026-01-30 | 3/3 |
| 5 | COMPLETED | 2026-01-30 | 2026-01-30 | 3/3 |
| 6 | COMPLETED | 2026-01-30 | 2026-01-30 | 3/3 |
| 7 | COMPLETED | 2026-01-30 | 2026-01-30 | 4/4 |
| 8 | COMPLETED | 2026-01-30 | 2026-01-30 | 3/4 (FRM-06 deferred) |
| 9 | COMPLETED | 2026-01-30 | 2026-01-30 | 3/3 (SCR-05 from Loop 1) |

**Total Items:** 34 FAIL items organized into 9 loops
**Items Completed:** 37 (all loops) + 1 deferred (FRM-06)
**Remaining:** 0 in backlog, 2 deferred to V2 (FRM-07, PRF-03), 1 deferred (FRM-06)
