import Foundation
import SwiftData

@Model
final class Note {
    @Attribute(.unique) var id: UUID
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

    @Relationship(deleteRule: .cascade, inverse: \Page.note)
    var pages: [Page] = []

    init(
        title: String,
        kind: NoteKind,
        folderID: UUID? = nil,
        coverColorHex: String = CoverPalette.defaultCover.hex
    ) {
        self.id = UUID()
        self.title = title
        self.kindRaw = kind.rawValue
        self.createdAt = Date()
        self.updatedAt = Date()
        self.lastOpenedAt = nil
        self.isFavorite = false
        self.isTrashed = false
        self.trashedAt = nil
        self.folderID = folderID
        self.tagNames = []
        self.plainText = ""
        self.coverColorHex = coverColorHex
        self.pdfPageCount = 0
        self.pages = []
    }

    var kind: NoteKind {
        get { NoteKind(rawValue: kindRaw) ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    var sortedPages: [Page] {
        pages.sorted { lhs, rhs in
            if lhs.order == rhs.order { return lhs.createdAt < rhs.createdAt }
            return lhs.order < rhs.order
        }
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled" : trimmed
    }

    var excerpt: String {
        plainText
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var pageCount: Int {
        switch kind {
        case .pdf: return max(pdfPageCount, 0)
        case .notebook: return pages.count
        case .text: return 1
        }
    }

    var searchableText: String {
        var parts = [title, plainText]
        parts.append(contentsOf: tagNames)
        return parts.joined(separator: " ").lowercased()
    }
}

@Model
final class Page {
    @Attribute(.unique) var id: UUID
    var order: Int
    var templateRaw: String
    var createdAt: Date
    var note: Note?

    init(order: Int, template: PaperTemplate) {
        self.id = UUID()
        self.order = order
        self.templateRaw = template.rawValue
        self.createdAt = Date()
        self.note = nil
    }

    var template: PaperTemplate {
        get { PaperTemplate(rawValue: templateRaw) ?? .ruled }
        set { templateRaw = newValue.rawValue }
    }

    func drawingKey(for noteID: UUID) -> String {
        "page-\(id.uuidString)"
    }
}

@Model
final class Folder {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var createdAt: Date
    var sortIndex: Int

    init(name: String, colorHex: String = CoverPalette.defaultFolder.hex, sortIndex: Int = 0) {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.createdAt = Date()
        self.sortIndex = sortIndex
    }
}
