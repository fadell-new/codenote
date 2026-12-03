import Combine
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            CNColor.canvas
                .ignoresSafeArea()

            NavigationSplitView(columnVisibility: $app.columnVisibility) {
                SidebarView()
                    .navigationSplitViewColumnWidth(min: 230, ideal: 264, max: 310)
                    .toolbar(.hidden, for: .navigationBar)
            } detail: {
                NavigationStack(path: $app.path) {
                    LibraryView()
                        .navigationDestination(for: AppRoute.self) { route in
                            switch route {
                            case .note(let id):
                                NoteHostView(noteID: id)
                            case .settings:
                                SettingsView()
                            }
                        }
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
            .navigationSplitViewStyle(.balanced)
        }
        .tint(CNColor.accent)
        .preferredColorScheme(app.preferredColorScheme)
        .overlay(alignment: .top) {
            if let toast = app.toast {
                CNToastView(text: toast.text, symbol: toast.symbol)
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .overlay {
            if app.isBusy {
                CNBusyOverlay(label: app.busyLabel)
                    .zIndex(30)
            }
        }
        .sheet(isPresented: $app.showNewNotebook) {
            NewNotebookSheet()
                .environmentObject(app)
        }
        .sheet(item: $app.shareItem) { item in
            ExportSheet(item: item)
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showRestorePrompt) {
            RestorePromptView()
                .environmentObject(app)
        }
        .fileImporter(
            isPresented: $app.showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task { await app.importPDF(from: url) }
            case .failure(let error):
                app.present(error, title: "Could not open file")
            }
        }
        .alert(item: $app.alert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .task {
            app.bootstrap()
        }
        .onOpenURL { url in
            app.handleOpenURL(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnNewNote)) { notification in
            let quick = (notification.object as? String) == "quick"
            app.createTextNote(title: quick ? "Quick Note" : "Untitled Note")
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnNewNotebook)) { _ in
            app.showNewNotebook = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnImportPDF)) { _ in
            app.showPDFImporter = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnToggleSidebar)) { _ in
            app.toggleSidebar()
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnFocusSearch)) { _ in
            app.focusSearch()
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnOpenSettings)) { _ in
            app.openSettings()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                NotificationCenter.default.post(name: .cnFlushEditors, object: nil)
            }
        }
    }
}

struct NoteHostView: View {
    @EnvironmentObject private var app: AppModel
    let noteID: UUID

    @State private var note: Note?
    @State private var missing = false

    var body: some View {
        Group {
            if let note {
                NoteEditorView(note: note)
                    .id(note.id)
            } else if missing {
                MissingNoteView()
            } else {
                ZStack {
                    CNColor.canvas.ignoresSafeArea()
                    ProgressView()
                        .tint(CNColor.accent)
                }
            }
        }
        .task(id: noteID) {
            load()
        }
    }

    private func load() {
        note = nil
        missing = false
        let notes = (try? app.context.fetch(FetchDescriptor<Note>())) ?? []
        if let found = notes.first(where: { $0.id == noteID && !$0.isTrashed }) {
            note = found
        } else {
            missing = true
        }
    }
}

private struct MissingNoteView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        EmptyStateView(
            symbol: "doc.questionmark",
            title: "Note not found",
            message: "This note may have been deleted or moved.",
            primaryTitle: "Back to Library",
            primaryAction: { app.dismissToLibrary() }
        )
        .background(CNColor.canvas)
    }
}
