import Foundation

// MARK: - Versioned backup schema

struct BackupManifest: Codable {
    var schemaVersion: Int
    var appVersion: String
    var exportedAt: Date
    var folders: [BackupFolder]
    var notes: [BackupNote]
}

struct BackupFolder: Codable {
    var id: UUID
    var name: String
    var colorHex: String
    var createdAt: Date
    var sortIndex: Int
}

struct BackupNote: Codable {
    var id: UUID
    var title: String
    var kindRaw: String
    var createdAt: Date
    var updatedAt: Date
    var lastOpenedAt: Date?
    var isFavorite: Bool
    var isTrashed: Bool
    var trashedAt: Date?
    var folderID: UUID?
    var tagNames: [String]
    var plainText: String
    var coverColorHex: String
    var pdfPageCount: Int
    var pages: [BackupPage]
}

struct BackupPage: Codable {
    var id: UUID
    var order: Int
    var templateRaw: String
    var createdAt: Date
}

struct RestorePackage {
    let manifest: BackupManifest
    let directory: URL
}

enum BackupError: LocalizedError {
    case invalidSchema
    case duplicateIdentifiers
    case missingManifest
    case nothingToRestore

    var errorDescription: String? {
        switch self {
        case .invalidSchema: return "This backup was made by an unsupported version of Codenote."
        case .duplicateIdentifiers: return "The backup contains duplicate identifiers."
        case .missingManifest: return "The backup is missing its manifest."
        case .nothingToRestore: return "The backup does not contain any notes."
        }
    }
}

final class BackupService {
    private let storage: StorageManager
    private let appVersion: String

    init(storage: StorageManager, appVersion: String) {
        self.storage = storage
        self.appVersion = appVersion
    }

    // MARK: - Export

    /// Must be called on the main actor because it reads SwiftData models.
    func makeManifest(notes: [Note], folders: [Folder]) -> BackupManifest {
        let backupFolders = folders.map {
            BackupFolder(
                id: $0.id,
                name: $0.name,
                colorHex: $0.colorHex,
                createdAt: $0.createdAt,
                sortIndex: $0.sortIndex
            )
        }

        let backupNotes = notes.map { note in
            BackupNote(
                id: note.id,
                title: note.title,
                kindRaw: note.kindRaw,
                createdAt: note.createdAt,
                updatedAt: note.updatedAt,
                lastOpenedAt: note.lastOpenedAt,
                isFavorite: note.isFavorite,
                isTrashed: note.isTrashed,
                trashedAt: note.trashedAt,
                folderID: note.folderID,
                tagNames: note.tagNames,
                plainText: note.plainText,
                coverColorHex: note.coverColorHex,
                pdfPageCount: note.pdfPageCount,
                pages: note.sortedPages.map {
                    BackupPage(
                        id: $0.id,
                        order: $0.order,
                        templateRaw: $0.templateRaw,
                        createdAt: $0.createdAt
                    )
                }
            )
        }

        return BackupManifest(
            schemaVersion: 1,
            appVersion: appVersion,
            exportedAt: Date(),
            folders: backupFolders,
            notes: backupNotes
        )
    }

    func writeBackup(manifest: BackupManifest) throws -> URL {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let manifestData = try encoder.encode(manifest)

        var sources: [ZipSource] = [ZipSource(name: "manifest.json", data: manifestData)]

        for note in manifest.notes {
            for file in storage.files(inNote: note.id) {
                let entry = "notes/\(note.id.uuidString)/\(file.relativePath)"
                let data = try Data(contentsOf: file.url, options: .mappedIfSafe)
                sources.append(ZipSource(name: entry, data: data))
            }
        }

        sources.sort { $0.name < $1.name }

        let exportDirectory = try storage.createFreshExportDirectory()
        let fileName = "Codenote-Backup-\(CNDate.fileName.string(from: Date())).zip"
        let destination = exportDirectory.appendingPathComponent(fileName)
        try ZipArchive.write(sources: sources, to: destination)
        return destination
    }

    // MARK: - Restore

    func prepareRestore(zipURL: URL) throws -> RestorePackage {
        let directory = try storage.createRestoreDirectory()
        do {
            try ZipArchive.extract(zipURL: zipURL, to: directory)
            let manifestURL = directory.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifestURL) else {
                throw BackupError.missingManifest
            }

            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let manifest = try decoder.decode(BackupManifest.self, from: data)

            guard manifest.schemaVersion == 1 else { throw BackupError.invalidSchema }
            guard !manifest.notes.isEmpty || !manifest.folders.isEmpty else {
                throw BackupError.nothingToRestore
            }

            let noteIDs = Set(manifest.notes.map(\.id))
            let folderIDs = Set(manifest.folders.map(\.id))
            guard noteIDs.count == manifest.notes.count,
                  folderIDs.count == manifest.folders.count else {
                throw BackupError.duplicateIdentifiers
            }

            return RestorePackage(manifest: manifest, directory: directory)
        } catch {
            storage.removeDirectory(directory)
            throw error
        }
    }

    /// Copies note folders for notes that do not already exist. Returns the
    /// IDs whose media was copied. Models are inserted by the caller.
    func installMedia(package: RestorePackage, existingNoteIDs: Set<UUID>) throws -> Set<UUID> {
        var copied = Set<UUID>()
        do {
            for note in package.manifest.notes where !existingNoteIDs.contains(note.id) {
                let source = package.directory
                    .appendingPathComponent("notes", isDirectory: true)
                    .appendingPathComponent(note.id.uuidString, isDirectory: true)
                let destination = storage.noteDirectory(note.id)
                if FileManager.default.fileExists(atPath: source.path) {
                    try storage.copyDirectory(from: source, to: destination)
                } else {
                    try storage.ensureNoteDirectory(note.id)
                }
                copied.insert(note.id)
            }
            return copied
        } catch {
            for id in copied {
                storage.deleteNoteDirectory(id)
            }
            throw error
        }
    }

    func cleanup(package: RestorePackage) {
        storage.removeDirectory(package.directory)
    }

    func cleanupRestoreDirectory() {
        storage.removeDirectory(storage.restoreDirectory)
    }
}
