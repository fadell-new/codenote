import SwiftData
import XCTest
@testable import Codenote

final class DataModelTests: XCTestCase {
    private var container: ModelContainer!

    override func setUpWithError() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(
            for: Note.self,
            Page.self,
            Folder.self,
            configurations: configuration
        )
    }

    override func tearDownWithError() throws {
        container = nil
    }

    @MainActor
    func testNotebookPagesPersistInOrder() throws {
        let context = container.mainContext
        let folder = Folder(name: "Research", colorHex: "587162", sortIndex: 0)
        context.insert(folder)

        let note = Note(title: "Thesis", kind: .notebook, folderID: folder.id)
        context.insert(note)

        for index in 0..<3 {
            let page = Page(order: index, template: index == 0 ? .ruled : .grid)
            context.insert(page)
            page.note = note
            if !note.pages.contains(where: { $0.id == page.id }) {
                note.pages.append(page)
            }
        }

        try context.save()
        XCTAssertEqual(note.pages.count, 3)
        XCTAssertEqual(note.sortedPages.map(\.order), [0, 1, 2])
        XCTAssertEqual(note.sortedPages.first?.template, .ruled)

        note.title = "Thesis Draft"
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Note>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.displayTitle, "Thesis Draft")
        XCTAssertEqual(fetched.first?.pages.count, 3)
    }

    @MainActor
    func testDeletingNoteCascadesPages() throws {
        let context = container.mainContext
        let note = Note(title: "Temporary", kind: .notebook)
        context.insert(note)
        let page = Page(order: 0, template: .blank)
        context.insert(page)
        page.note = note
        if !note.pages.contains(where: { $0.id == page.id }) {
            note.pages.append(page)
        }
        try context.save()

        context.delete(note)
        try context.save()

        let pages = try context.fetch(FetchDescriptor<Page>())
        XCTAssertTrue(pages.isEmpty)
    }

    func testFolderDefaultsAndSearchText() {
        let note = Note(title: "Design Notes", kind: .text)
        note.plainText = "A quiet interface"
        note.tagNames = ["design", "UI"]
        XCTAssertTrue(note.searchableText.contains("design"))
        XCTAssertTrue(note.searchableText.contains("quiet"))
        XCTAssertEqual(note.excerpt, "A quiet interface")
        XCTAssertEqual(CoverPalette.covers.count, 8)
        XCTAssertEqual(CoverPalette.folderColors.count, 6)
    }

    func testBackupManifestCodable() throws {
        let note = BackupNote(
            id: UUID(),
            title: "Backup",
            kindRaw: NoteKind.notebook.rawValue,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_100),
            lastOpenedAt: nil,
            isFavorite: true,
            isTrashed: false,
            trashedAt: nil,
            folderID: nil,
            tagNames: ["one"],
            plainText: "text",
            coverColorHex: "33544A",
            pdfPageCount: 0,
            pages: [
                BackupPage(
                    id: UUID(),
                    order: 0,
                    templateRaw: PaperTemplate.grid.rawValue,
                    createdAt: Date(timeIntervalSince1970: 1_700_000_000)
                )
            ]
        )
        let manifest = BackupManifest(
            schemaVersion: 1,
            appVersion: "1.0.0",
            exportedAt: Date(timeIntervalSince1970: 1_700_000_200),
            folders: [],
            notes: [note]
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(manifest)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(BackupManifest.self, from: data)

        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.notes.count, 1)
        XCTAssertEqual(decoded.notes.first?.pages.first?.templateRaw, PaperTemplate.grid.rawValue)
        XCTAssertTrue(decoded.notes.first?.isFavorite == true)
    }
}
