import SwiftUI

extension Notification.Name {
    static let cnNewNote = Notification.Name("codenote.newNote")
    static let cnNewNotebook = Notification.Name("codenote.newNotebook")
    static let cnImportPDF = Notification.Name("codenote.importPDF")
    static let cnToggleSidebar = Notification.Name("codenote.toggleSidebar")
    static let cnFocusSearch = Notification.Name("codenote.focusSearch")
    static let cnOpenSettings = Notification.Name("codenote.openSettings")
    static let cnFlushEditors = Notification.Name("codenote.flushEditors")
}

struct CodenoteCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Note") {
                NotificationCenter.default.post(name: .cnNewNote, object: nil)
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("Quick Note") {
                NotificationCenter.default.post(name: .cnNewNote, object: "quick")
            }
            .keyboardShortcut("q", modifiers: [.command, .shift])

            Button("New Notebook…") {
                NotificationCenter.default.post(name: .cnNewNotebook, object: nil)
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])

            Button("Import PDF…") {
                NotificationCenter.default.post(name: .cnImportPDF, object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])
        }

        CommandMenu("View") {
            Button("Toggle Sidebar") {
                NotificationCenter.default.post(name: .cnToggleSidebar, object: nil)
            }
            .keyboardShortcut("\\", modifiers: .command)

            Button("Search Notes") {
                NotificationCenter.default.post(name: .cnFocusSearch, object: nil)
            }
            .keyboardShortcut("f", modifiers: .command)

            Divider()

            Button("Settings…") {
                NotificationCenter.default.post(name: .cnOpenSettings, object: nil)
            }
            .keyboardShortcut(",", modifiers: .command)
        }
    }
}
