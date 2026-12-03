import Foundation

enum StorageError: LocalizedError {
    case missingDocument
    case unreadableDocument

    var errorDescription: String? {
        switch self {
        case .missingDocument: return "The document could not be found."
        case .unreadableDocument: return "The document could not be read."
        }
    }
}

final class StorageManager {
    let root: URL
    private let fileManager = FileManager.default

    init(root: URL) {
        self.root = root
    }

    static func liveRoot() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Codenote", isDirectory: true)
    }

    static func cacheRoot() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Codenote", isDirectory: true)
    }

    var notesDirectory: URL {
        root.appendingPathComponent("Notes", isDirectory: true)
    }

    var exportsDirectory: URL {
        StorageManager.cacheRoot().appendingPathComponent("Exports", isDirectory: true)
    }

    var restoreDirectory: URL {
        StorageManager.cacheRoot().appendingPathComponent("Restore", isDirectory: true)
    }

    func prepare() throws {
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: notesDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: exportsDirectory, withIntermediateDirectories: true)
    }

    func noteDirectory(_ noteID: UUID) -> URL {
        notesDirectory.appendingPathComponent(noteID.uuidString, isDirectory: true)
    }

    func pagesDirectory(_ noteID: UUID) -> URL {
        noteDirectory(noteID).appendingPathComponent("pages", isDirectory: true)
    }

    func ensureNoteDirectory(_ noteID: UUID) throws {
        try fileManager.createDirectory(at: pagesDirectory(noteID), withIntermediateDirectories: true)
    }

    func textURL(_ noteID: UUID) -> URL {
        noteDirectory(noteID).appendingPathComponent("document.richtext")
    }

    func pdfURL(_ noteID: UUID) -> URL {
        noteDirectory(noteID).appendingPathComponent("document.pdf")
    }

    func previewURL(_ noteID: UUID) -> URL {
        noteDirectory(noteID).appendingPathComponent("preview.png")
    }

    func pdfTextURL(_ noteID: UUID) -> URL {
        noteDirectory(noteID).appendingPathComponent("pdf-text.json")
    }

    func write(_ data: Data, to url: URL) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    func readData(at url: URL) throws -> Data {
        guard fileManager.fileExists(atPath: url.path) else {
            throw StorageError.missingDocument
        }
        return try Data(contentsOf: url)
    }

    func deleteNoteDirectory(_ noteID: UUID) {
        try? fileManager.removeItem(at: noteDirectory(noteID))
    }

    func deleteFile(at url: URL) {
        try? fileManager.removeItem(at: url)
    }

    func createFreshExportDirectory() throws -> URL {
        try fileManager.createDirectory(at: exportsDirectory, withIntermediateDirectories: true)
        let directory = exportsDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func clearExports() {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: exportsDirectory,
            includingPropertiesForKeys: nil
        ) else { return }
        for url in contents {
            try? fileManager.removeItem(at: url)
        }
    }

    func createRestoreDirectory() throws -> URL {
        try fileManager.createDirectory(at: restoreDirectory, withIntermediateDirectories: true)
        let directory = restoreDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func removeDirectory(_ url: URL) {
        try? fileManager.removeItem(at: url)
    }

    func copyDirectory(from source: URL, to destination: URL) throws {
        guard fileManager.fileExists(atPath: source.path) else {
            throw StorageError.missingDocument
        }
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try fileManager.copyItem(at: source, to: destination)
    }

    func copyFile(from source: URL, to destination: URL) throws {
        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: source, to: destination)
    }

    /// All regular files under a note directory, relative to that directory.
    func files(inNote noteID: UUID) -> [(relativePath: String, url: URL, size: Int64)] {
        let base = noteDirectory(noteID)
        guard let enumerator = fileManager.enumerator(
            at: base,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var results: [(String, URL, Int64)] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            let relative = url.path.replacingOccurrences(of: base.path + "/", with: "")
            results.append((relative, url, Int64(values?.fileSize ?? 0)))
        }
        return results.sorted { $0.0 < $1.0 }
    }

    func storageSize() -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            if values?.isRegularFile == true {
                total += Int64(values?.fileSize ?? 0)
            }
        }
        return total
    }

    func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }
}
