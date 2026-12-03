import SwiftData
import XCTest
@testable import Codenote

final class StorageManagerTests: XCTestCase {
    private var root: URL!
    private var storage: StorageManager!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodenoteStorageTests-\(UUID().uuidString)", isDirectory: true)
        storage = StorageManager(root: root)
        try storage.prepare()
    }

    override func tearDownWithError() throws {
        if let root {
            try? FileManager.default.removeItem(at: root)
        }
    }

    func testAtomicWriteReadAndDelete() throws {
        let id = UUID()
        try storage.ensureNoteDirectory(id)
        let url = storage.textURL(id)
        let data = Data("Hello, โลก".utf8)

        try storage.write(data, to: url)
        XCTAssertEqual(try storage.readData(at: url), data)
        XCTAssertEqual(storage.fileSize(at: url), Int64(data.count))

        storage.deleteNoteDirectory(id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storage.noteDirectory(id).path))
    }

    func testFileEnumeration() throws {
        let id = UUID()
        try storage.ensureNoteDirectory(id)
        try storage.write(Data(repeating: 1, count: 10), to: storage.pagesDirectory(id).appendingPathComponent("one.drawing"))
        try storage.write(Data(repeating: 2, count: 20), to: storage.pdfTextURL(id))

        let files = storage.files(inNote: id)
        XCTAssertEqual(files.count, 2)
        XCTAssertEqual(files.map { $0.relativePath }.sorted(), ["pages/one.drawing", "pdf-text.json"])
        XCTAssertEqual(files.reduce(0) { $0 + $1.size }, 30)
    }

    func testCopyNoteDirectory() throws {
        let source = UUID()
        let destination = UUID()
        try storage.ensureNoteDirectory(source)
        try storage.write(Data("copy me".utf8), to: storage.previewURL(source))
        try storage.copyDirectory(from: storage.noteDirectory(source), to: storage.noteDirectory(destination))
        XCTAssertEqual(try storage.readData(at: storage.previewURL(destination)), Data("copy me".utf8))
    }
}
