import SwiftUI
import SheetForgeCore
import UniformTypeIdentifiers

/// Sheet tab bar for switching between sheets
public struct SheetTabBar: View {
    @ObservedObject var document: SpreadsheetDocument
    @State private var editingIndex: Int?
    @State private var editingName: String = ""
    @State private var draggingIndex: Int?

    public init(document: SpreadsheetDocument) {
        self.document = document
    }

    public var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 1) {
                    ForEach(Array(document.workbook.sheets.enumerated()), id: \.offset) { index, sheet in
                        SheetTab(
                            name: sheet.name,
                            isSelected: index == document.activeSheetIndex,
                            isEditing: editingIndex == index,
                            editingName: $editingName,
                            onSelect: {
                                document.activeSheetIndex = index
                            },
                            onDoubleClick: {
                                editingIndex = index
                                editingName = sheet.name
                            },
                            onEndEditing: {
                                if !editingName.isEmpty && editingName != sheet.name {
                                    document.renameSheet(at: index, to: editingName)
                                }
                                editingIndex = nil
                            },
                            onDelete: document.workbook.sheets.count > 1 ? {
                                document.deleteSheet(at: index)
                            } : nil
                        )
                        .opacity(draggingIndex == index ? 0.5 : 1.0)
                        .onDrag {
                            draggingIndex = index
                            return NSItemProvider(object: String(index) as NSString)
                        }
                        .onDrop(of: [UTType.text], delegate: SheetTabDropDelegate(
                            index: index,
                            draggingIndex: $draggingIndex,
                            document: document
                        ))
                        .contextMenu {
                            Button("Rename...") {
                                editingIndex = index
                                editingName = sheet.name
                            }
                            Button("Duplicate") {
                                document.duplicateSheet(at: index)
                            }
                            if document.workbook.sheets.count > 1 {
                                Divider()
                                Button("Delete", role: .destructive) {
                                    document.deleteSheet(at: index)
                                }
                            }
                        }
                    }
                }
            }

            Divider()
                .frame(height: 20)
                .padding(.horizontal, 4)

            Button(action: {
                document.addSheet()
            }) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 8)
        }
        .frame(height: 28)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct SheetTab: View {
    let name: String
    let isSelected: Bool
    let isEditing: Bool
    @Binding var editingName: String
    let onSelect: () -> Void
    let onDoubleClick: () -> Void
    let onEndEditing: () -> Void
    let onDelete: (() -> Void)?

    var body: some View {
        Group {
            if isEditing {
                TextField("", text: $editingName, onCommit: onEndEditing)
                    .textFieldStyle(.plain)
                    .frame(minWidth: 60)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
            } else {
                Text(name)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
        }
        .background(isSelected ? Color(NSColor.selectedContentBackgroundColor).opacity(0.3) : Color.clear)
        .cornerRadius(4)
        .onTapGesture(count: 2) {
            onDoubleClick()
        }
        .onTapGesture(count: 1) {
            onSelect()
        }
    }
}

/// Drop delegate for sheet tab reordering
struct SheetTabDropDelegate: DropDelegate {
    let index: Int
    @Binding var draggingIndex: Int?
    let document: SpreadsheetDocument

    func performDrop(info: DropInfo) -> Bool {
        guard let sourceIndex = draggingIndex, sourceIndex != index else {
            draggingIndex = nil
            return false
        }

        // Reorder sheets
        document.reorderSheet(from: sourceIndex, to: index)
        draggingIndex = nil
        return true
    }

    func dropEntered(info: DropInfo) {
        // Visual feedback is handled by opacity change
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        // Reset visual feedback
    }
}

#Preview {
    let doc = SpreadsheetDocument()
    _ = doc.workbook.addSheet(name: "Sheet2")
    _ = doc.workbook.addSheet(name: "Sheet3")
    return SheetTabBar(document: doc)
}
