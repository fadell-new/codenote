import Foundation

// MARK: - Document kinds

enum NoteKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case text
    case notebook
    case pdf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .text: return "Text Note"
        case .notebook: return "Notebook"
        case .pdf: return "PDF"
        }
    }

    var shortTitle: String {
        switch self {
        case .text: return "Note"
        case .notebook: return "Notebook"
        case .pdf: return "PDF"
        }
    }

    var symbol: String {
        switch self {
        case .text: return "text.alignleft"
        case .notebook: return "book.closed"
        case .pdf: return "doc.richtext"
        }
    }
}

// MARK: - Paper

enum PaperTemplate: String, Codable, CaseIterable, Identifiable, Hashable {
    case blank
    case ruled
    case grid
    case dotted
    case cornell
    case music

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blank: return "Blank"
        case .ruled: return "Ruled"
        case .grid: return "Grid"
        case .dotted: return "Dotted"
        case .cornell: return "Cornell"
        case .music: return "Music Sheet"
        }
    }

    var subtitle: String {
        switch self {
        case .blank: return "Clean space"
        case .ruled: return "Classic lines"
        case .grid: return "Even squares"
        case .dotted: return "Light dots"
        case .cornell: return "Notes and cues"
        case .music: return "Six staves"
        }
    }

    var symbol: String {
        switch self {
        case .blank: return "doc"
        case .ruled: return "list.bullet"
        case .grid: return "square.grid.3x3"
        case .dotted: return "circle.grid.3x3"
        case .cornell: return "rectangle.split.2x1"
        case .music: return "music.note"
        }
    }
}

// MARK: - Covers and tags

struct CoverColor: Identifiable, Hashable {
    let name: String
    let hex: String

    var id: String { hex }
}

enum CoverPalette {
    static let covers: [CoverColor] = [
        CoverColor(name: "Forest", hex: "33544A"),
        CoverColor(name: "Ink", hex: "2C2E2B"),
        CoverColor(name: "Clay", hex: "8C4F3D"),
        CoverColor(name: "Ocean", hex: "33505F"),
        CoverColor(name: "Plum", hex: "5B435F"),
        CoverColor(name: "Ochre", hex: "8A6B3A"),
        CoverColor(name: "Slate", hex: "4A5055"),
        CoverColor(name: "Sand", hex: "CBB998")
    ]

    static let folderColors: [CoverColor] = [
        CoverColor(name: "Sage", hex: "587162"),
        CoverColor(name: "Clay", hex: "8C5C49"),
        CoverColor(name: "Slate", hex: "596877"),
        CoverColor(name: "Rose", hex: "8B5A58"),
        CoverColor(name: "Plum", hex: "6C5A76"),
        CoverColor(name: "Olive", hex: "777044")
    ]

    static var defaultCover: CoverColor { covers[0] }
    static var defaultFolder: CoverColor { folderColors[0] }
}

enum TagPalette {
    static let colors: [String] = [
        "3F6355", "6E5439", "3E5C72", "7A4A43", "5B4B70", "5B6338", "7C4A60", "425F62"
    ]

    static func hex(for name: String) -> String {
        let scalarTotal = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return colors[scalarTotal % colors.count]
    }
}

// MARK: - Appearance and layout

enum AppAppearance: String, CaseIterable, Identifiable, Hashable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }
}

enum LibraryLayout: String, Hashable {
    case grid
    case list
}

enum NoteSort: String, CaseIterable, Identifiable, Hashable {
    case updated
    case created
    case title

    var id: String { rawValue }

    var title: String {
        switch self {
        case .updated: return "Last Edited"
        case .created: return "Date Created"
        case .title: return "Title"
        }
    }

    var symbol: String {
        switch self {
        case .updated: return "clock.arrow.circlepath"
        case .created: return "calendar"
        case .title: return "textformat.abc"
        }
    }
}

// MARK: - Navigation

enum LibraryFilter: Hashable {
    case all
    case recent
    case favorites
    case trash
    case folder(UUID)
    case tag(String)

    var isTrash: Bool {
        if case .trash = self { return true }
        return false
    }

    var folderID: UUID? {
        if case .folder(let id) = self { return id }
        return nil
    }

    var tagName: String? {
        if case .tag(let name) = self { return name }
        return nil
    }
}

enum AppRoute: Hashable {
    case note(UUID)
    case settings
}

// MARK: - Drawing tools

enum DrawingTool: String, CaseIterable, Identifiable, Hashable {
    case pen
    case pencil
    case highlighter
    case eraser
    case lasso
    case shape

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pen: return "Pen"
        case .pencil: return "Pencil"
        case .highlighter: return "Highlighter"
        case .eraser: return "Eraser"
        case .lasso: return "Lasso"
        case .shape: return "Shape"
        }
    }

    var symbol: String {
        switch self {
        case .pen: return "pencil.tip"
        case .pencil: return "pencil"
        case .highlighter: return "highlighter"
        case .eraser: return "eraser"
        case .lasso: return "lasso"
        case .shape: return "square.on.circle"
        }
    }
}

enum ShapeKind: String, CaseIterable, Identifiable, Hashable {
    case line
    case arrow
    case rectangle
    case ellipse

    var id: String { rawValue }

    var title: String {
        switch self {
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .rectangle: return "Rectangle"
        case .ellipse: return "Ellipse"
        }
    }

    var symbol: String {
        switch self {
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        }
    }
}

enum ExportFormat {
    case pdf
    case png
}
