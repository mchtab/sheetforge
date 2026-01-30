# Excel/Sheets Core UX Expectations Checklist

This checklist defines the core UX behaviors expected from a modern spreadsheet editor, focused on what users encounter in their first 30 minutes of use.

**Scope bounds:** Conditional formatting, data validation, named ranges, macros, charts, pivots, collaboration, and AI features are explicitly excluded.

---

## 1. Selection & Navigation (12 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| SEL-01 | Arrow keys move selection one cell | Pressing arrow key moves selection in that direction; wraps or stops at edges | KeyDown handler for arrow codes |
| SEL-02 | Shift+Arrow extends selection | Shift+arrow expands selection from anchor | Modify anchor/extent on shift key |
| SEL-03 | Cmd+Arrow jumps to edge of data region | Cmd+Arrow jumps to last non-empty cell in direction (or edge) | Scan for empty→non-empty boundary |
| SEL-04 | Cmd+Shift+Arrow extends to edge | Combines jump-to-edge with selection extension | Same scan, extend extent |
| SEL-05 | Click column header selects entire column | Single click on "A" header selects all cells in column A | Set selection mode to .columns |
| SEL-06 | Click row header selects entire row | Single click on row number selects all cells in that row | Set selection mode to .rows |
| SEL-07 | Shift+click extends selection | Clicking with Shift held extends selection from anchor to clicked cell | Update extent, keep anchor |
| SEL-08 | Click corner (row/col intersection) selects all | Clicking top-left corner selects entire sheet | selection = .entireSheet() |
| SEL-09 | Tab moves to next cell, Shift+Tab to previous | Tab moves right; Shift+Tab moves left; at edge, wraps to next/prev row | Handle in non-edit mode too |
| SEL-10 | Enter moves down, Shift+Enter moves up | Enter moves down; Shift+Enter moves up (outside edit mode) | KeyDown handler for Return |
| SEL-11 | Cmd+A selects all cells | Cmd+A selects entire sheet (already works) | Verify .entireSheet mode |
| SEL-12 | Home/End navigation | Home goes to column A; End goes to last column with data; Cmd+Home goes to A1 | KeyDown for Home/End codes |

---

## 2. Editing (10 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| EDT-01 | Double-click enters edit mode | Double-click on cell starts editing with caret at end | mouseDown count == 2 |
| EDT-02 | F2 enters edit mode | F2 key starts editing current cell | KeyCode check for F2 |
| EDT-03 | Typing replaces cell content | Typing printable character clears cell and starts editing | Already implemented |
| EDT-04 | Escape cancels edit without saving | Escape key discards changes and exits edit mode | Already implemented |
| EDT-05 | Enter commits and moves down | Enter commits edit and moves selection down | Already implemented |
| EDT-06 | Tab commits and moves right | Tab commits edit and moves selection right | Already implemented |
| EDT-07 | Shift+Enter commits and moves up | Shift+Enter commits and moves selection up | Check modifier in commit |
| EDT-08 | Shift+Tab commits and moves left | Shift+Tab commits and moves selection left | Check modifier in commit |
| EDT-09 | Delete/Backspace clears selection | Delete key clears content of selected cells (outside edit) | Already works for single cell |
| EDT-10 | Clicking outside cell commits edit | Clicking another cell commits current edit, then selects new cell | Check if editing before selection change |

---

## 3. Clipboard & Paste (6 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| CLP-01 | Copy multi-cell as TSV | Cmd+C on selection copies tab-separated values | Already implemented |
| CLP-02 | Paste TSV respects selection size | Pasting TSV into larger selection tiles the data | Loop paste data across selection |
| CLP-03 | Paste extends sheet if needed | Pasting beyond current bounds auto-expands sheet | ensureCapacity in paste handler |
| CLP-04 | Cut removes source after paste | Cmd+X marks cut; source cleared only after paste | Store cut source, clear on paste |
| CLP-05 | Copy includes formulas (not just values) | Copy preserves formula text; paste adjusts references | Store raw strings; adjust refs on paste |
| CLP-06 | Paste Values Only option | Menu option to paste calculated values without formulas | Add menu item, strip '=' prefix |

---

## 4. Column/Row Operations (10 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| COL-01 | Double-click column edge auto-fits width | Double-click between column headers auto-sizes to content | Measure text, update columnMeta.width |
| COL-02 | Drag column edge resizes column | Dragging column header border changes column width | Mouse tracking, update width |
| COL-03 | Drag row edge resizes row | Dragging row header border changes row height | Add rowMeta.height, track drag |
| COL-04 | Right-click header shows context menu | Right-click on column/row header shows Insert/Delete/Hide menu | NSMenu on right-click |
| COL-05 | Insert row/column at selection | Insert Row Above/Below, Insert Column Left/Right via menu | Already works via menu |
| COL-06 | Delete row/column at selection | Delete selected rows/columns via menu | Already works via menu |
| COL-07 | Hide/Unhide columns | Right-click menu allows hiding columns; Unhide restores | Add hiddenColumns set to Sheet |
| COL-08 | Hide/Unhide rows | Right-click menu allows hiding rows; Unhide restores | Add hiddenRows set to Sheet |
| COL-09 | Column reorder via drag | Drag column header to reorder columns | Already implemented |
| COL-10 | Multiple column/row selection for batch ops | Shift+click or drag on headers selects multiple columns/rows | Extend selection in header area |

---

## 5. Scrolling & Viewport (5 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| SCR-01 | Arrow key scrolls to keep selection visible | Moving selection via keyboard auto-scrolls viewport | scrollRectToVisible after selection change |
| SCR-02 | Frozen row/column headers | Row numbers and column letters stay visible during scroll | Already implemented |
| SCR-03 | Autoscroll while drag-selecting | Dragging selection near edge auto-scrolls | Timer-based scroll during mouseDragged |
| SCR-04 | Smooth scrolling with trackpad | Trackpad gestures scroll smoothly | NSScrollView default behavior |
| SCR-05 | Page Up/Down scrolls viewport | Page Up/Down scrolls by visible height | KeyDown for PageUp/PageDown |

---

## 6. Find/Replace (5 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| FND-01 | Cmd+F opens find panel | Cmd+F toggles find panel visibility | Already implemented |
| FND-02 | Find next/previous with Enter/Shift+Enter | Enter in find field goes to next match; Shift+Enter to previous | Already implemented |
| FND-03 | Highlight all matches visually | All matching cells get subtle highlight; current match distinct | Draw match highlights in grid |
| FND-04 | Find within selection option | Checkbox to limit search to current selection | Add scope option to FindReplacePanel |
| FND-05 | Cmd+G / Cmd+Shift+G for next/prev | Standard shortcuts for Find Next / Find Previous | Menu items with keyboard shortcuts |

---

## 7. Formula Editing UX (7 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| FRM-01 | Click cell while editing formula inserts reference | Clicking cell during formula edit inserts A1 reference | Already implemented |
| FRM-02 | Drag during formula edit creates range | Dragging creates A1:B2 range reference | Already implemented |
| FRM-03 | Colored reference highlighting | Cell references in formula shown in colors matching highlighted cells | Already implemented |
| FRM-04 | Arrow keys in formula navigate text (not cells) | Arrow keys move caret in formula text, not cell selection | Already works in edit mode |
| FRM-05 | F4 toggles absolute reference | F4 key cycles through A1 → $A$1 → A$1 → $A1 → A1 | Parse reference, cycle $ prefix |
| FRM-06 | Parentheses matching highlight | Matching parens highlighted when caret adjacent | Flash matching paren in text field |
| FRM-07 | Function autocomplete dropdown | Typing function name shows completion popup | NSPopover with function list |

---

## 8. Fill & Series (4 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| FIL-01 | Fill handle appears on selection | Small square at bottom-right of selection for drag-fill | Draw 6×6 square on selection rect |
| FIL-02 | Drag fill handle copies cell | Dragging fill handle copies cell content (adjusting formula refs) | Track fill drag, replicate content |
| FIL-03 | Drag fill with numbers creates series | Dragging fill on number increments (1,2,3...) | Detect numeric pattern, increment |
| FIL-04 | Cmd+D fills down, Cmd+R fills right | Cmd+D copies top cell of selection down; Cmd+R copies left cell right | Menu items with shortcuts |

---

## 9. Sorting & Filtering UX (4 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| SRT-01 | Sort respects header row | Sorting excludes first row when marked as header | Check hasHeaderRow, skip row 0 |
| SRT-02 | Sort preserves row integrity | Sorting keeps all columns together per row | Already implemented |
| SRT-03 | Filter dropdown on header | Filter icon in header cells; click shows unique values dropdown | Add filter button, NSPopover picker |
| SRT-04 | Clear filters option | Menu or button to remove all active filters | Add clear action to toolbar/menu |

---

## 10. Errors & Feedback (4 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| ERR-01 | Formula errors display Excel-style codes | Show #DIV/0!, #VALUE!, #REF!, #NAME?, #N/A, #CIRCULAR! | Already implemented |
| ERR-02 | Hover on error shows explanation | Tooltip on error cell explains the error | NSView tooltip or popover on hover |
| ERR-03 | Invalid formula shows error on commit | Committing unparseable formula shows error (not crash) | Catch parse errors, show alert |
| ERR-04 | Visual indicator for cells with errors | Error cells have red text or icon | Already shows red text |

---

## 11. Multi-Sheet UX (4 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| SHT-01 | Click tab switches sheet | Single-click on sheet tab changes active sheet | Already implemented |
| SHT-02 | Double-click tab renames | Double-click tab enters inline rename mode | Already implemented |
| SHT-03 | Right-click tab shows context menu | Context menu with Rename/Duplicate/Delete/Insert | Already implemented |
| SHT-04 | Drag tab reorders sheets | Drag sheet tab to reorder sheets in workbook | Add drag reorder to SheetTabBar |

---

## 12. Performance (3 items)

| ID | Expected Behavior | Acceptance Criteria | Implementation Note |
|----|-------------------|---------------------|---------------------|
| PRF-01 | 10k rows scrolls without jank | Scrolling through 10,000 rows maintains 60fps | Virtualized rendering (already done) |
| PRF-02 | Cell edits commit in <100ms | Editing a cell and pressing Enter completes quickly | Profile setCell + recalculate |
| PRF-03 | Large paste doesn't freeze UI | Pasting 1000 cells completes without spinning beachball | Batch updates, async if needed |

---

## Summary

**Total items: 60** (within scope limit)

| Category | Count |
|----------|-------|
| Selection & Navigation | 12 |
| Editing | 10 |
| Clipboard & Paste | 6 |
| Column/Row Operations | 10 |
| Scrolling & Viewport | 5 |
| Find/Replace | 5 |
| Formula Editing UX | 7 |
| Fill & Series | 4 |
| Sorting & Filtering | 4 |
| Errors & Feedback | 4 |
| Multi-Sheet UX | 4 |
| Performance | 3 |

---

## Out of Scope (V2)

The following are explicitly excluded from this audit:
- Conditional formatting
- Data validation rules
- Named ranges
- Macros / scripting
- Charts and graphs
- Pivot tables
- Real-time collaboration
- AI-powered features
- Print layout / page breaks
- Comments / notes
- Freeze panes (beyond headers)
- Split view
- Custom number formats
- Merged cells
