import XCTest
@testable import Codenote

final class ZipArchiveTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodenoteZipTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    func testRoundTripPreservesNamesAndBytes() throws {
        let binary = Data((0..<4096).map { _ in UInt8.random(in: 0...255) })
        let sources = [
            ZipSource(name: "manifest.json", data: Data(#"{"schemaVersion":1}"#.utf8)),
            ZipSource(name: "notes/ABC/pages/page-1.drawing", data: binary),
            ZipSource(name: "notes/ไฟล์ทดสอบ/document.richtext", data: Data("ภาษาไทย".utf8))
        ]

        let zipURL = directory.appendingPathComponent("backup.zip")
        try ZipArchive.write(sources: sources, to: zipURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: zipURL.path))

        let extracted = directory.appendingPathComponent("out", isDirectory: true)
        let names = try ZipArchive.extract(zipURL: zipURL, to: extracted)
        XCTAssertEqual(Set(names), Set(sources.map(\.name)))

        let readBack = try Data(contentsOf: extracted.appendingPathComponent("notes/ABC/pages/page-1.drawing"))
        XCTAssertEqual(readBack, binary)

        let thai = try String(
            contentsOf: extracted.appendingPathComponent("notes/ไฟล์ทดสอบ/document.richtext"),
            encoding: .utf8
        )
        XCTAssertEqual(thai, "ภาษาไทย")
    }

    func testRejectsUnsafeEntryNames() throws {
        let zipURL = directory.appendingPathComponent("bad.zip")
        XCTAssertThrowsError(
            try ZipArchive.write(
                sources: [ZipSource(name: "../escape.txt", data: Data("no".utf8))],
                to: zipURL
            )
        )
        XCTAssertThrowsError(
            try ZipArchive.write(
                sources: [ZipSource(name: "/absolute.txt", data: Data("no".utf8))],
                to: zipURL
            )
        )
    }

    func testEmptyArchive() throws {
        let zipURL = directory.appendingPathComponent("empty.zip")
        try ZipArchive.write(sources: [], to: zipURL)
        let extracted = directory.appendingPathComponent("empty", isDirectory: true)
        XCTAssertEqual(try ZipArchive.extract(zipURL: zipURL, to: extracted), [])
    }

    func testCRCKnownVector() {
        // CRC-32 of "123456789"
        XCTAssertEqual(ZipArchive.crc32(Data("123456789".utf8)), 0xCBF43926)
    }
}
