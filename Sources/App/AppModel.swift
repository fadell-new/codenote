import Foundation
import PDFKit
import SwiftData
import SwiftUI
import UIKit

struct AppAlert: Identifiable {
    let id = UUID()
    var title: String
    var message: String
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var symbol: String = "checkmark"
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
    let subtitle: String
    var symbol: String = "square.and.arrow.up"
}

@MainActor
final class AppModel: ObservableObject {
    let container: ModelContainer
    let context: ModelContext
    let storage: StorageManager
    let drawings: DrawingStore
    let richText: RichTextStore
    let pdf: PDFService
    let exporters: ExportService
    let backups: BackupService

    @Published var filter: LibraryFilter = .all {
        didSet {
            guard filter != oldValue else { return }
            path.removeAll()
            searchText = ""
        }
    }
    @Published var path: [AppRoute] = []
    @Published var searchText = ""
    @Published var searchFocusToken = 0
    @Published var columnVisibility: NavigationSplitViewVisibility = .all

    @Published var appearance: AppAppearance = .system {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: "cn.appearance") }
    }
    @Published var pencilOnly = false {
        didSet { UserDefaults.standard.set(pencilOnly, forKey: "cn.pencilOnly") }
    }
    @Published var defaultTemplate: PaperTemplate = .ruled {
        didSet { UserDefaults.standard.set(defaultTemplate.rawValue, forKey: "cn.defaultPaper") }
    }

    @Published var showNewNotebook = false
    @Published var showPDFImporter = false
    @Published var isBusy = false
    @Published var busyLabel = "Working…"
    @Published var alert: AppAlert?
    @Published var toast: ToastMessage?
    @Published var shareItem: ShareItem?
    @Published var pendingRestore: RestorePackage?
    @Published var showRestorePrompt = false

    private var didBootstrap = false
    private var toastTask: Task<Void, Never>?

    init(container: ModelContainer, startupError: Error? = nil) {
        self.container = container
        self.context = container.mainContext

        let storage = StorageManager(root: StorageManager.liveRoot())
        let drawings = DrawingStore(storage: storage)
        let richText = RichTextStore(storage: storage)
        let pdf = PDFService(storage: storage, drawings: drawings)
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

        self.storage = storage
        self.drawings = drawings
        self.richText = richText
        self.pdf = pdf
        self.exporters = ExportService(
            storage: storage,
            drawings: drawings,
            richText: richText,
            pdf: pdf
        )
        self.backups = BackupService(storage: storage, appVersion: version)

        let defaults = UserDefaults.standard
        self.appearance = AppAppearance(rawValue: defaults.string(forKey: "cn.appearance") ?? "") ?? .system
        self.pencilOnly = defaults.bool(forKey: "cn.pencilOnly")
        self.defaultTemplate = PaperTemplate(rawValue: defaults.string(forKey: "cn.defaultPaper") ?? "") ?? .ruled

        if let startupError {
            self.alert = AppAlert(
                title: "Storage could not be opened",
                message: startupError.localizedDescription
            )
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var currentFolderID: UUID? {
        if case .folder(let id) = filter { return id }
        return nil
    }

    var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    var buildVersion: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    // MARK: - Lifecycle

    func bootstrap() {
        guard !didBootstrap else { return }
        didBootstrap = true

        do {
            try storage.prepare()
        } catch {
            present(error, title: "Storage unavailable")
        }

        storage.clearExports()
        backups.cleanupRestoreDirectory()
        purgeExpiredTrash()
        seedWelcomeIfNeeded()
    }

    private func seedWelcomeIfNeeded() {
        let key = "cn.didSeedWelcome"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)

        let existing = (try? context.fetchCount(FetchDescriptor<Note>())) ?? 0
        guard existing == 0 else { return }

        let note = Note(title: "Welcome to Codenote", kind: .text)
        context.insert(note)
        do {
            try storage.ensureNoteDirectory(note.id)
            let document = RichTextStore.welcomeDocument()
            try richText.saveImmediately(document, noteID: note.id)
            note.plainText = document.string
            note.updatedAt = Date()
            try context.save()
        } catch {
            context.delete(note)
            try? context.save()
        }
    }

    private func purgeExpiredTrash() {
        let cutoff = Date().addingTimeInterval(-30 * 24 * 60 * 60)
        guard let notes = try? context.fetch(FetchDescriptor<Note>()) else { return }
        let expired = notes.filter { note in
            note.isTrashed && (note.trashedAt ?? note.updatedAt) < cutoff
        }
        guard !expired.isEmpty else { return }
        for note in expired {
            context.delete(note)
        }
        do {
            try context.save()
            for note in expired {
                storage.deleteNoteDirectory(note.id)
            }
        } catch {
            context.rollback()
        }
    }

    // MARK: - Saving

    func saveContext() {
        do {
            try context.save()
        } catch {
            present(error, title: "Could not save")
        }
    }

    func ensureTitle(for note: Note) {
        let trimmed = note.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            note.title = note.kind == .notebook ? "Untitled Notebook" : "Untitled Note"
        } else if note.title != trimmed {
            note.title = trimmed
        }
        note.updatedAt = Date()
        saveContext()
    }

    // MARK: - Creation

    @discardableResult
    func createTextNote(title: String = "Untitled Note", open: Bool = true) -> Note {
        if filter.isTrash { filter = .all }

        let note = Note(title: title, kind: .text, folderID: currentFolderID)
        if case .tag(let tag) = filter {
            note.tagNames = [tag]
        }
        context.insert(note)
        try? storage.ensureNoteDirectory(note.id)
        saveContext()

        if open { openNote(note) }
        return note
    }

    @discardableResult
    func createNotebook(name: String, template: PaperTemplate, coverHex: String) -> Note {
        if filter.isTrash { filter = .all }

        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = Note(
            title: trimmed.isEmpty ? "Untitled Notebook" : trimmed,
            kind: .notebook,
            folderID: currentFolderID,
            coverColorHex: coverHex
        )
        if case .tag(let tag) = filter {
            note.tagNames = [tag]
        }
        context.insert(note)
        try? storage.ensureNoteDirectory(note.id)

        let page = Page(order: 0, template: template)
        context.insert(page)
        page.note = note
        if !note.pages.contains(where: { $0.id == page.id }) {
            note.pages.append(page)
        }
        saveContext()
        showNewNotebook = false
        openNote(note)
        return note
    }

    // MARK: - Navigation

    func openNote(_ note: Note) {
        guard !note.isTrashed else { return }
        note.lastOpenedAt = Date()
        saveContext()
        path = [.note(note.id)]
    }

    func openSettings() {
        path = [.settings]
    }

    func dismissToLibrary() {
        path.removeAll()
    }

    func toggleSidebar() {
        columnVisibility = columnVisibility == .detailOnly ? .all : .detailOnly
    }

    func focusSearch() {
        path.removeAll()
        searchFocusToken += 1
    }

    // MARK: - Pages

    @discardableResult
    func addPage(to note: Note, template: PaperTemplate? = nil) -> Page? {
        guard note.kind == .notebook else { return nil }
        let nextOrder = (note.pages.map(\.order).max() ?? -1) + 1
        let page = Page(order: nextOrder, template: template ?? defaultTemplate)
        context.insert(page)
        page.note = note
        if !note.pages.contains(where: { $0.id == page.id }) {
            note.pages.append(page)
        }
        note.updatedAt = Date()
        try? storage.ensureNoteDirectory(note.id)
        saveContext()
        return page
    }

    func deletePage(_ page: Page, from note: Note) {
        guard note.kind == .notebook, note.pages.count > 1 else {
            toastMessage("A notebook needs at least one page", symbol: "exclamationmark.triangle")
            return
        }
        let key = page.drawingKey(for: note.id)
        note.pages.removeAll { $0.id == page.id }
        context.delete(page)

        for (index, remaining) in note.sortedPages.enumerated() {
            remaining.order = index
        }
        drawings.delete(noteID: note.id, key: key)
        note.updatedAt = Date()
        saveContext()
    }

    @discardableResult
    func duplicatePage(_ page: Page, from note: Note) -> Page? {
        guard note.kind == .notebook else { return nil }
        let sorted = note.sortedPages
        guard sorted.contains(where: { $0.id == page.id }) else { return nil }
        let insertionOrder = page.order + 1

        for item in sorted where item.order >= insertionOrder {
            item.order += 1
        }

        let copy = Page(order: insertionOrder, template: page.template)
        context.insert(copy)
        copy.note = note
        if !note.pages.contains(where: { $0.id == copy.id }) {
            note.pages.append(copy)
        }

        drawings.copy(
            noteID: note.id,
            from: page.drawingKey(for: note.id),
            to: copy.drawingKey(for: note.id)
        )
        note.updatedAt = Date()
        saveContext()
        return copy
    }

    func movePages(in note: Note, from source: IndexSet, to destination: Int) {
        var sorted = note.sortedPages
        sorted.move(fromOffsets: source, toOffset: destination)
        for (index, page) in sorted.enumerated() {
            page.order = index
        }
        note.updatedAt = Date()
        saveContext()
    }

    func setTemplate(_ template: PaperTemplate, for page: Page) {
        page.template = template
        if let note = page.note {
            note.updatedAt = Date()
        }
        saveContext()
    }

    // MARK: - Note actions

    func toggleFavorite(_ note: Note) {
        note.isFavorite.toggle()
        note.updatedAt = Date()
        saveContext()
        CNHaptics.selection()
    }

    func move(_ note: Note, to folderID: UUID?) {
        note.folderID = folderID
        note.updatedAt = Date()
        saveContext()
        if let folderID,
           let folder = (try? context.fetch(FetchDescriptor<Folder>()))?.first(where: { $0.id == folderID }) {
            toastMessage("Moved to \(folder.name)", symbol: "folder")
        } else {
            toastMessage("Removed from folder", symbol: "folder")
        }
    }

    func updateTags(_ note: Note, tags: [String]) {
        var seen = Set<String>()
        var cleaned: [String] = []
        for raw in tags {
            var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            while value.hasPrefix("#") { value.removeFirst() }
            guard !value.isEmpty else { continue }
            let key = value.lowercased()
            if seen.insert(key).inserted {
                cleaned.append(value)
            }
        }
        note.tagNames = Array(cleaned.prefix(12))
        note.updatedAt = Date()
        saveContext()
    }

    func renameTag(_ oldName: String, to newName: String) {
        var cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard !cleaned.isEmpty, cleaned.caseInsensitiveCompare(oldName) != .orderedSame else { return }

        guard let notes = try? context.fetch(FetchDescriptor<Note>()) else { return }
        for note in notes {
            guard note.tagNames.contains(where: { $0.caseInsensitiveCompare(oldName) == .orderedSame }) else {
                continue
            }
            var seen = Set<String>()
            var deduped: [String] = []
            for tag in note.tagNames {
                let value = tag.caseInsensitiveCompare(oldName) == .orderedSame ? cleaned : tag
                let key = value.lowercased()
                if seen.insert(key).inserted {
                    deduped.append(value)
                }
            }
            note.tagNames = deduped
            note.updatedAt = Date()
        }
        saveContext()
        if case .tag(let current) = filter, current.caseInsensitiveCompare(oldName) == .orderedSame {
            filter = .tag(cleaned)
        }
        toastMessage("Tag renamed")
    }

    func deleteTag(_ name: String) {
        guard let notes = try? context.fetch(FetchDescriptor<Note>()) else { return }
        for note in notes where note.tagNames.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            note.tagNames.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
            note.updatedAt = Date()
        }
        saveContext()
        if case .tag(let current) = filter, current.caseInsensitiveCompare(name) == .orderedSame {
            filter = .all
        }
        toastMessage("Tag removed")
    }

    func duplicate(_ note: Note) {
        let copy = Note(
            title: "\(note.displayTitle) Copy",
            kind: note.kind,
            folderID: note.folderID,
            coverColorHex: note.coverColorHex
        )
        copy.plainText = note.plainText
        copy.tagNames = note.tagNames
        copy.isFavorite = note.isFavorite
        copy.pdfPageCount = note.pdfPageCount
        context.insert(copy)
        try? storage.ensureNoteDirectory(copy.id)

        switch note.kind {
        case .text:
            if FileManager.default.fileExists(atPath: storage.textURL(note.id).path) {
                try? storage.copyFile(from: storage.textURL(note.id), to: storage.textURL(copy.id))
            }

        case .pdf:
            if FileManager.default.fileExists(atPath: storage.pdfURL(note.id).path) {
                try? storage.copyFile(from: storage.pdfURL(note.id), to: storage.pdfURL(copy.id))
            }
            if FileManager.default.fileExists(atPath: storage.previewURL(note.id).path) {
                try? storage.copyFile(from: storage.previewURL(note.id), to: storage.previewURL(copy.id))
            }
            if FileManager.default.fileExists(atPath: storage.pdfTextURL(note.id).path) {
                try? storage.copyFile(from: storage.pdfTextURL(note.id), to: storage.pdfTextURL(copy.id))
            }
            for index in 0..<note.pdfPageCount {
                drawings.copyDrawing(
                    noteID: note.id,
                    key: "pdf-\(index)",
                    to: copy.id,
                    newKey: "pdf-\(index)"
                )
            }

        case .notebook:
            for (index, page) in note.sortedPages.enumerated() {
                let newPage = Page(order: index, template: page.template)
                context.insert(newPage)
                newPage.note = copy
                if !copy.pages.contains(where: { $0.id == newPage.id }) {
                    copy.pages.append(newPage)
                }
                drawings.copyDrawing(
                    noteID: note.id,
                    key: page.drawingKey(for: note.id),
                    to: copy.id,
                    newKey: newPage.drawingKey(for: copy.id)
                )
            }
        }

        saveContext()
        toastMessage("Duplicated")
        openNote(copy)
    }

    func trash(_ note: Note) {
        note.isTrashed = true
        note.trashedAt = Date()
        note.updatedAt = Date()
        saveContext()
        if path.contains(.note(note.id)) {
            path.removeAll()
        }
        toastMessage("Moved to Recently Deleted", symbol: "trash")
    }

    func restore(_ note: Note) {
        note.isTrashed = false
        note.trashedAt = nil
        note.updatedAt = Date()
        saveContext()
        toastMessage("Restored", symbol: "arrow.uturn.backward")
    }

    func deletePermanently(_ note: Note) {
        if path.contains(.note(note.id)) {
            path.removeAll()
        }
        context.delete(note)
        do {
            try context.save()
            storage.deleteNoteDirectory(note.id)
            toastMessage("Note deleted", symbol: "trash")
        } catch {
            present(error, title: "Could not delete note")
        }
    }

    func emptyTrash() {
        guard let notes = try? context.fetch(FetchDescriptor<Note>()) else { return }
        let trashed = notes.filter(\.isTrashed)
        guard !trashed.isEmpty else { return }
        let ids = trashed.map(\.id)
        for note in trashed {
            context.delete(note)
        }
        do {
            try context.save()
            for id in ids { storage.deleteNoteDirectory(id) }
            toastMessage("Trash emptied", symbol: "trash")
        } catch {
            present(error, title: "Could not empty trash")
        }
    }

    func refreshPDFPreview(_ note: Note) {
        guard note.kind == .pdf else { return }
        try? pdf.makePreview(noteID: note.id)
        note.updatedAt = Date()
        saveContext()
    }

    // MARK: - Folders

    @discardableResult
    func createFolder(name: String, colorHex: String) -> Folder? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let existing = (try? context.fetch(FetchDescriptor<Folder>())) ?? []
        guard !existing.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            toastMessage("A folder with that name already exists", symbol: "exclamationmark.triangle")
            return nil
        }
        let nextIndex = (existing.map(\.sortIndex).max() ?? -1) + 1
        let folder = Folder(name: trimmed, colorHex: colorHex, sortIndex: nextIndex)
        context.insert(folder)
        saveContext()
        toastMessage("Folder created", symbol: "folder")
        return folder
    }

    func renameFolder(_ folder: Folder, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        folder.name = trimmed
        saveContext()
    }

    func deleteFolder(_ folder: Folder) {
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        for note in notes where note.folderID == folder.id {
            note.folderID = nil
            note.updatedAt = Date()
        }
        context.delete(folder)
        if filter == .folder(folder.id) { filter = .all }
        saveContext()
        toastMessage("Folder deleted", symbol: "folder")
    }

    // MARK: - Export and share

    func export(_ note: Note, format: ExportFormat, pageIndex: Int = 0) {
        guard !isBusy else { return }
        NotificationCenter.default.post(name: .cnFlushEditors, object: nil)
        let sortedPages = note.sortedPages
        let snapshots = sortedPages.enumerated().map { index, page in
            NotebookPageSnapshot(id: page.id, order: index, template: page.template)
        }
        let selectedPage = snapshots.indices.contains(pageIndex) ? snapshots[pageIndex] : snapshots.first

        let noteID = note.id
        let title = note.displayTitle
        let kind = note.kind
        let coverHex = note.coverColorHex
        let createdAt = note.createdAt
        let fallbackText = note.plainText
        let exporters = self.exporters

        isBusy = true
        busyLabel = format == .pdf ? "Preparing PDF…" : "Preparing image…"

        Task {
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    switch format {
                    case .pdf:
                        return try exporters.exportPDF(
                            noteID: noteID,
                            title: title,
                            kind: kind,
                            pages: snapshots,
                            coverHex: coverHex,
                            createdAt: createdAt,
                            fallbackText: fallbackText
                        )
                    case .png:
                        return try exporters.exportPNG(
                            noteID: noteID,
                            title: title,
                            kind: kind,
                            pageIndex: max(0, pageIndex),
                            notebookPage: selectedPage
                        )
                    }
                }.value

                isBusy = false
                CNHaptics.success()
                shareItem = ShareItem(
                    url: url,
                    title: "Export ready",
                    subtitle: url.lastPathComponent,
                    symbol: format == .pdf ? "doc.richtext" : "photo"
                )
            } catch {
                isBusy = false
                present(error, title: "Export failed")
            }
        }
    }

    func createBackup() {
        guard !isBusy else { return }
        NotificationCenter.default.post(name: .cnFlushEditors, object: nil)
        let notes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        let folders = (try? context.fetch(FetchDescriptor<Folder>())) ?? []
        let manifest = backups.makeManifest(notes: notes, folders: folders)
        let service = backups

        isBusy = true
        busyLabel = "Preparing backup…"

        Task {
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    try service.writeBackup(manifest: manifest)
                }.value
                isBusy = false
                CNHaptics.success()
                shareItem = ShareItem(
                    url: url,
                    title: "Backup ready",
                    subtitle: "\(notes.count) notes · \(folders.count) folders",
                    symbol: "archivebox"
                )
            } catch {
                isBusy = false
                present(error, title: "Backup failed")
            }
        }
    }

    func importBackup(from url: URL) {
        guard !isBusy else { return }
        let service = backups
        isBusy = true
        busyLabel = "Reading backup…"

        Task {
            do {
                let package = try await Task.detached(priority: .userInitiated) {
                    let access = url.startAccessingSecurityScopedResource()
                    defer {
                        if access { url.stopAccessingSecurityScopedResource() }
                    }
                    let tempDirectory = FileManager.default.temporaryDirectory
                        .appendingPathComponent("CodenoteImport", isDirectory: true)
                    try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
                    let tempZip = tempDirectory.appendingPathComponent("\(UUID().uuidString).zip")
                    try? FileManager.default.removeItem(at: tempZip)
                    try FileManager.default.copyItem(at: url, to: tempZip)
                    defer { try? FileManager.default.removeItem(at: tempZip) }
                    return try service.prepareRestore(zipURL: tempZip)
                }.value

                isBusy = false
                pendingRestore = package
                showRestorePrompt = true
            } catch {
                isBusy = false
                present(error, title: "Backup could not be read")
            }
        }
    }

    var restoreSummary: String {
        guard let pendingRestore else { return "" }
        let manifest = pendingRestore.manifest
        let date = manifest.exportedAt.formatted(date: .abbreviated, time: .omitted)
        return "Created \(date). Contains \(manifest.notes.count) notes and \(manifest.folders.count) folders. Existing notes will be kept."
    }

    func applyPendingRestore() {
        guard let package = pendingRestore, !isBusy else { return }
        showRestorePrompt = false
        let manifest = package.manifest
        let service = backups

        let existingNotes = (try? context.fetch(FetchDescriptor<Note>())) ?? []
        let existingFolders = (try? context.fetch(FetchDescriptor<Folder>())) ?? []
        let preexistingNoteIDs = Set(existingNotes.map(\.id))
        var existingNoteIDs = preexistingNoteIDs
        var existingFolderIDs = Set(existingFolders.map(\.id))

        isBusy = true
        busyLabel = "Restoring notes…"

        Task {
            var copiedIDs = Set<UUID>()
            do {
                let idsToCopy = preexistingNoteIDs
                copiedIDs = try await Task.detached(priority: .userInitiated) {
                    try service.installMedia(package: package, existingNoteIDs: idsToCopy)
                }.value

                for folder in manifest.folders where !existingFolderIDs.contains(folder.id) {
                    let newFolder = Folder(name: folder.name, colorHex: folder.colorHex, sortIndex: folder.sortIndex)
                    newFolder.id = folder.id
                    newFolder.createdAt = folder.createdAt
                    context.insert(newFolder)
                    existingFolderIDs.insert(folder.id)
                }

                var imported = 0
                var skipped = 0

                for backupNote in manifest.notes {
                    if existingNoteIDs.contains(backupNote.id) {
                        skipped += 1
                        continue
                    }

                    let resolvedFolder = backupNote.folderID.flatMap { id in
                        existingFolderIDs.contains(id) ? id : nil
                    }
                    let note = Note(
                        title: backupNote.title,
                        kind: NoteKind(rawValue: backupNote.kindRaw) ?? .text,
                        folderID: resolvedFolder,
                        coverColorHex: backupNote.coverColorHex
                    )
                    note.id = backupNote.id
                    note.kindRaw = backupNote.kindRaw
                    note.createdAt = backupNote.createdAt
                    note.updatedAt = backupNote.updatedAt
                    note.lastOpenedAt = backupNote.lastOpenedAt
                    note.isFavorite = backupNote.isFavorite
                    note.isTrashed = backupNote.isTrashed
                    note.trashedAt = backupNote.trashedAt
                    note.tagNames = backupNote.tagNames
                    note.plainText = backupNote.plainText
                    note.pdfPageCount = backupNote.pdfPageCount
                    context.insert(note)

                    for backupPage in backupNote.pages {
                        let page = Page(
                            order: backupPage.order,
                            template: PaperTemplate(rawValue: backupPage.templateRaw) ?? defaultTemplate
                        )
                        page.id = backupPage.id
                        page.createdAt = backupPage.createdAt
                        context.insert(page)
                        page.note = note
                        if !note.pages.contains(where: { $0.id == page.id }) {
                            note.pages.append(page)
                        }
                    }

                    existingNoteIDs.insert(backupNote.id)
                    imported += 1
                }

                try context.save()
                service.cleanup(package: package)
                pendingRestore = nil
                isBusy = false
                CNHaptics.success()

                var message = "Restored \(imported) \(imported == 1 ? "note" : "notes")"
                if skipped > 0 { message += " · skipped \(skipped) existing" }
                toastMessage(message, symbol: "arrow.down.doc")
            } catch {
                context.rollback()
                for id in copiedIDs where !preexistingNoteIDs.contains(id) {
                    storage.deleteNoteDirectory(id)
                }
                service.cleanup(package: package)
                pendingRestore = nil
                isBusy = false
                present(error, title: "Restore failed")
            }
        }
    }

    func cancelPendingRestore() {
        showRestorePrompt = false
        guard let package = pendingRestore else { return }
        backups.cleanup(package: package)
        pendingRestore = nil
    }

    func storageSize() async -> Int64 {
        let storage = self.storage
        return await Task.detached(priority: .utility) {
            storage.storageSize()
        }.value
    }

    // MARK: - PDF import

    func importPDF(from url: URL) async {
        guard !isBusy else { return }
        if filter.isTrash { filter = .all }

        let noteID = UUID()
        let title = url.deletingPathExtension().lastPathComponent
        let folderID = currentFolderID
        let storage = self.storage
        let pdf = self.pdf

        isBusy = true
        busyLabel = "Importing PDF…"
        var importedNote: Note?

        do {
            try storage.ensureNoteDirectory(noteID)
            let destination = storage.pdfURL(noteID)

            let result = try await Task.detached(priority: .userInitiated) {
                let access = url.startAccessingSecurityScopedResource()
                defer {
                    if access { url.stopAccessingSecurityScopedResource() }
                }

                try FileManager.default.copyItem(at: url, to: destination)
                guard let document = PDFDocument(url: destination) else {
                    throw PDFServiceError.unreadablePDF
                }
                let text = String((document.string ?? "").prefix(250_000))
                return (document.pageCount, text)
            }.value

            let note = Note(
                title: title.isEmpty ? "Imported PDF" : title,
                kind: .pdf,
                folderID: folderID
            )
            note.id = noteID
            note.pdfPageCount = result.0
            note.plainText = result.1
            context.insert(note)
            importedNote = note
            try context.save()

            try? pdf.makePreview(noteID: noteID)
            isBusy = false
            openNote(note)
            toastMessage("PDF imported", symbol: "doc.richtext")

        } catch {
            if let importedNote {
                context.delete(importedNote)
                try? context.save()
            }
            isBusy = false
            storage.deleteNoteDirectory(noteID)
            present(error, title: "Could not import PDF")
        }
    }

    func handleOpenURL(_ url: URL) {
        guard url.pathExtension.lowercased() == "pdf" else { return }
        Task { await importPDF(from: url) }
    }

    // MARK: - Messaging

    func present(_ error: Error, title: String) {
        alert = AppAlert(title: title, message: error.localizedDescription)
    }

    func toastMessage(_ text: String, symbol: String = "checkmark") {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) {
            toast = ToastMessage(text: text, symbol: symbol)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) {
                self?.toast = nil
            }
        }
    }
}
