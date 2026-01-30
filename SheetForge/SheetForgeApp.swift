import SwiftUI
import SheetForgeCore
import SheetForgeIO
import SheetForgeUI

@main
struct SheetForgeApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: SheetForgeDocument()) { file in
            ContentView(document: file.$document)
        }
        .commands {
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    NotificationCenter.default.post(name: .undoAction, object: nil)
                }
                .keyboardShortcut("z", modifiers: .command)

                Button("Redo") {
                    NotificationCenter.default.post(name: .redoAction, object: nil)
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Cut") {
                    NotificationCenter.default.post(name: .cutAction, object: nil)
                }
                .keyboardShortcut("x", modifiers: .command)

                Button("Copy") {
                    NotificationCenter.default.post(name: .copyAction, object: nil)
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Paste") {
                    NotificationCenter.default.post(name: .pasteAction, object: nil)
                }
                .keyboardShortcut("v", modifiers: .command)

                Button("Paste Values Only") {
                    NotificationCenter.default.post(name: .pasteValuesAction, object: nil)
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Divider()

                Button("Select All") {
                    NotificationCenter.default.post(name: .selectAllAction, object: nil)
                }
                .keyboardShortcut("a", modifiers: .command)

                Divider()

                Button("Fill Down") {
                    NotificationCenter.default.post(name: .fillDownAction, object: nil)
                }
                .keyboardShortcut("d", modifiers: .command)

                Button("Fill Right") {
                    NotificationCenter.default.post(name: .fillRightAction, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            CommandGroup(after: .textEditing) {
                Button("Find...") {
                    NotificationCenter.default.post(name: .findAction, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("Find Next") {
                    NotificationCenter.default.post(name: .findNextAction, object: nil)
                }
                .keyboardShortcut("g", modifiers: .command)

                Button("Find Previous") {
                    NotificationCenter.default.post(name: .findPreviousAction, object: nil)
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            }

            CommandMenu("Data") {
                Button("Clean Mode...") {
                    NotificationCenter.default.post(name: .cleanModeAction, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Divider()

                Button("Insert Row Above") {
                    NotificationCenter.default.post(name: .insertRowAction, object: nil)
                }

                Button("Insert Column Left") {
                    NotificationCenter.default.post(name: .insertColumnAction, object: nil)
                }

                Divider()

                Button("Delete Row") {
                    NotificationCenter.default.post(name: .deleteRowAction, object: nil)
                }

                Button("Delete Column") {
                    NotificationCenter.default.post(name: .deleteColumnAction, object: nil)
                }

                Divider()

                Button("Sort Ascending") {
                    NotificationCenter.default.post(name: .sortAscendingAction, object: nil)
                }

                Button("Sort Descending") {
                    NotificationCenter.default.post(name: .sortDescendingAction, object: nil)
                }
            }

            CommandMenu("Sheet") {
                Button("Add Sheet") {
                    NotificationCenter.default.post(name: .addSheetAction, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("Duplicate Sheet") {
                    NotificationCenter.default.post(name: .duplicateSheetAction, object: nil)
                }

                Button("Delete Sheet") {
                    NotificationCenter.default.post(name: .deleteSheetAction, object: nil)
                }
            }
        }
    }
}

extension Notification.Name {
    static let undoAction = Notification.Name("undoAction")
    static let redoAction = Notification.Name("redoAction")
    static let findAction = Notification.Name("findAction")
    static let findNextAction = Notification.Name("findNextAction")
    static let findPreviousAction = Notification.Name("findPreviousAction")
    static let cleanModeAction = Notification.Name("cleanModeAction")

    static let cutAction = Notification.Name("cutAction")
    static let copyAction = Notification.Name("copyAction")
    static let pasteAction = Notification.Name("pasteAction")
    static let pasteValuesAction = Notification.Name("pasteValuesAction")
    static let selectAllAction = Notification.Name("selectAllAction")
    static let fillDownAction = Notification.Name("fillDownAction")
    static let fillRightAction = Notification.Name("fillRightAction")

    static let insertRowAction = Notification.Name("insertRowAction")
    static let insertColumnAction = Notification.Name("insertColumnAction")
    static let deleteRowAction = Notification.Name("deleteRowAction")
    static let deleteColumnAction = Notification.Name("deleteColumnAction")
    static let sortAscendingAction = Notification.Name("sortAscendingAction")
    static let sortDescendingAction = Notification.Name("sortDescendingAction")

    static let addSheetAction = Notification.Name("addSheetAction")
    static let duplicateSheetAction = Notification.Name("duplicateSheetAction")
    static let deleteSheetAction = Notification.Name("deleteSheetAction")
}
