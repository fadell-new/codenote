import SwiftData
import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var app: AppModel
    @Query(sort: \Note.updatedAt, order: .reverse) private var notes: [Note]
    @Query(sort: \Folder.sortIndex) private var folders: [Folder]

    @AppStorage("cn.layout") private var layoutRaw = LibraryLayout.grid.rawValue
    @AppStorage("cn.sort") private var sortRaw = NoteSort.updated.rawValue

    @FocusState private var searchFocused: Bool
    @State private var showEmptyTrashConfirm = false

    private var layout: LibraryLayout {
        LibraryLayout(rawValue: layoutRaw) ?? .grid
    }

    private var sort: NoteSort {
        NoteSort(rawValue: sortRaw) ?? .updated
    }

    private var layoutBinding: Binding<LibraryLayout> {
        Binding(
            get: { layout },
            set: { layoutRaw = $0.rawValue }
        )
    }

    private var folderNames: [UUID: String] {
        Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0.name) })
    }

    private var query: String {
        app.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool { !query.isEmpty }

    private var displayedNotes: [Note] {
        var source: [Note]

        if app.filter.isTrash {
            source = notes.filter(\.isTrashed)
        } else if isSearching {
            source = notes.filter { !$0.isTrashed }
        } else {
            switch app.filter {
            case .all:
                source = notes.filter { !$0.isTrashed }
            case .recent:
                let cutoff = Date().addingTimeInterval(-30 * 24 * 60 * 60)
                source = notes.filter { !$0.isTrashed && $0.updatedAt > cutoff }
            case .favorites:
                source = notes.filter { !$0.isTrashed && $0.isFavorite }
            case .folder(let id):
                source = notes.filter { !$0.isTrashed && $0.folderID == id }
            case .tag(let tag):
                source = notes.filter {
                    !$0.isTrashed && $0.tagNames.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
                }
            case .trash:
                source = notes.filter(\.isTrashed)
            }
        }

        if isSearching {
            let tokens = query
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                .split(whereSeparator: \.isWhitespace)
                .map(String.init)

            source = source.filter { note in
                var haystack = note.searchableText
                if let folderID = note.folderID, let name = folderNames[folderID] {
                    haystack += " " + name
                }
                haystack = haystack.folding(
                    options: [.caseInsensitive, .diacriticInsensitive],
                    locale: .current
                )
                return tokens.allSatisfy { haystack.contains($0) }
            }
        }

        return source.sorted(by: sortComparator)
    }

    private var headerTitle: String {
        switch app.filter {
        case .all: return "All Notes"
        case .recent: return "Recent"
        case .favorites: return "Favorites"
        case .trash: return "Recently Deleted"
        case .folder(let id): return folderNames[id] ?? "Folder"
        case .tag(let name): return name
        }
    }

    private var headerEyebrow: String {
        switch app.filter {
        case .all, .recent, .favorites: return "Library"
        case .trash: return "Trash"
        case .folder: return "Folder"
        case .tag: return "Tag"
        }
    }

    private var headerSymbol: String {
        switch app.filter {
        case .all: return "square.grid.2x2"
        case .recent: return "clock"
        case .favorites: return "star"
        case .trash: return "trash"
        case .folder: return "folder"
        case .tag: return "tag"
        }
    }

    private var subtitle: String {
        if isSearching {
            return displayedNotes.count == 1 ? "1 result" : "\(displayedNotes.count) results"
        }
        if app.filter.isTrash {
            return displayedNotes.isEmpty ? "Empty" : "Kept for 30 days"
        }
        return displayedNotes.count == 1 ? "1 note" : "\(displayedNotes.count) notes"
    }

    var body: some View {
        ZStack {
            CNColor.canvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                content
            }
        }
        .onChange(of: app.searchFocusToken) { _, _ in
            searchFocused = true
        }
        .onChange(of: app.filter) { _, _ in
            searchFocused = false
        }
        .confirmationDialog(
            "Empty Recently Deleted?",
            isPresented: $showEmptyTrashConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete All Permanently", role: .destructive) {
                app.emptyTrash()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes every note in Recently Deleted. It cannot be undone.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 13) {
                CNIconButton(
                    symbol: "sidebar.left",
                    size: 14,
                    help: app.columnVisibility == .detailOnly ? "Show Sidebar" : "Hide Sidebar"
                ) {
                    app.toggleSidebar()
                }
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: headerSymbol)
                            .font(.system(size: 9, weight: .semibold))
                        Text(headerEyebrow.uppercased())
                            .font(CNFont.text(9.5, weight: .semibold))
                            .tracking(1.3)
                    }
                    .foregroundStyle(CNColor.tertiaryText)

                    Text(headerTitle)
                        .font(CNFont.display(31, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(subtitle)
                        .font(CNFont.text(12.5))
                        .foregroundStyle(CNColor.secondaryText)
                }

                Spacer(minLength: 12)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    searchField
                        .frame(maxWidth: 360)
                    Spacer(minLength: 10)
                    sortMenu
                    layoutControl
                    primaryAction
                }

                VStack(alignment: .leading, spacing: 10) {
                    searchField
                    HStack(spacing: 10) {
                        sortMenu
                        layoutControl
                        Spacer(minLength: 6)
                        primaryAction
                    }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: CNMetrics.contentMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(CNColor.canvas)
    }

    private var searchField: some View {
        CNSearchField(
            text: $app.searchText,
            placeholder: app.filter.isTrash ? "Search Recently Deleted" : "Search all notes",
            focused: $searchFocused
        )
    }

    private var sortMenu: some View {
        Menu {
            ForEach(NoteSort.allCases) { option in
                Button {
                    sortRaw = option.rawValue
                } label: {
                    Label(option.title, systemImage: option == sort ? "checkmark" : option.symbol)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 11, weight: .medium))
                Text(sort.title)
                    .font(CNFont.text(12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(CNColor.secondaryText)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
            )
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Sort notes")
    }

    private var layoutControl: some View {
        CNSegmentedControl(
            selection: layoutBinding,
            segments: [
                .init(value: .grid, title: "Grid", symbol: "square.grid.2x2"),
                .init(value: .list, title: "List", symbol: "list.bullet")
            ]
        )
        .accessibilityLabel("Layout")
    }

    @ViewBuilder
    private var primaryAction: some View {
        if app.filter.isTrash {
            Button {
                showEmptyTrashConfirm = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Empty")
                        .font(CNFont.text(12, weight: .semibold))
                }
                .foregroundStyle(CNColor.danger)
                .padding(.horizontal, 11)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(CNColor.dangerSoft)
                )
            }
            .buttonStyle(.plain)
            .disabled(displayedNotes.isEmpty)
            .opacity(displayedNotes.isEmpty ? 0.45 : 1)
        } else {
            Button {
                app.createTextNote()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("New Note")
                        .font(CNFont.text(12.5, weight: .semibold))
                }
                .foregroundStyle(CNColor.onAccent)
                .padding(.horizontal, 13)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(CNColor.accent)
                )
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var content: some View {
        ScrollView(.vertical, showsIndicators: false) {
            if displayedNotes.isEmpty {
                emptyState
            } else if layout == .grid {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 168, maximum: 222), spacing: 20)],
                    spacing: 24
                ) {
                    ForEach(displayedNotes) { note in
                        NoteCard(note: note, folders: folders)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 6)
                .padding(.bottom, 48)
                .frame(maxWidth: CNMetrics.contentMaxWidth)
                .frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(displayedNotes) { note in
                        NoteRow(note: note, folders: folders)
                        if note.id != displayedNotes.last?.id {
                            CNDivider()
                                .padding(.leading, 86)
                        }
                    }
                }
                .background(CNColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(CNColor.border, lineWidth: 1)
                )
                .padding(.horizontal, 28)
                .padding(.top, 6)
                .padding(.bottom, 48)
                .frame(maxWidth: CNMetrics.contentMaxWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder
    private var emptyState: some View {
        if isSearching {
            EmptyStateView(
                symbol: "magnifyingglass",
                title: "No matches",
                message: "Nothing in this library matches “\(query)”. Try a shorter phrase or a different word.",
                primaryTitle: "Clear Search",
                primaryAction: {
                    app.searchText = ""
                    searchFocused = true
                }
            )
            .padding(.top, 24)
        } else if app.filter.isTrash {
            EmptyStateView(
                symbol: "trash",
                title: "Nothing deleted",
                message: "Notes you remove will rest here for 30 days before they are cleared.",
                primaryTitle: "Back to All Notes",
                primaryAction: { app.filter = .all }
            )
            .padding(.top, 24)
        } else if case .favorites = app.filter {
            EmptyStateView(
                symbol: "star",
                title: "No favorites yet",
                message: "Favourite the notes you return to and they will gather here.",
                primaryTitle: "Browse Notes",
                primaryAction: { app.filter = .all }
            )
            .padding(.top, 24)
        } else if case .tag(let tag) = app.filter {
            EmptyStateView(
                symbol: "tag",
                title: "No notes with this tag",
                message: "The tag “\(tag)” is not attached to any active note.",
                primaryTitle: "All Notes",
                primaryAction: { app.filter = .all }
            )
            .padding(.top, 24)
        } else if app.filter.folderID != nil {
            EmptyStateView(
                symbol: "folder",
                title: "This folder is quiet",
                message: "Start a note here, or drag an existing note onto the folder in the sidebar.",
                primaryTitle: "New Note",
                primaryAction: { app.createTextNote() }
            )
            .padding(.top, 24)
        } else {
            EmptyStateView(
                title: "A quiet place for your thoughts",
                message: "Write, sketch, or bring in a PDF. Everything you make stays on this iPad.",
                primaryTitle: "New Note",
                primaryAction: { app.createTextNote() },
                secondaryTitle: "New Notebook",
                secondaryAction: { app.showNewNotebook = true }
            )
            .padding(.top, 24)
        }
    }

    private func sortComparator(_ lhs: Note, _ rhs: Note) -> Bool {
        switch sort {
        case .updated:
            if lhs.updatedAt == rhs.updatedAt { return lhs.createdAt > rhs.createdAt }
            return lhs.updatedAt > rhs.updatedAt
        case .created:
            return lhs.createdAt > rhs.createdAt
        case .title:
            return lhs.displayTitle.localizedStandardCompare(rhs.displayTitle) == .orderedAscending
        }
    }
}

// MARK: - Cards

struct NoteCard: View {
    @EnvironmentObject private var app: AppModel
    let note: Note
    let folders: [Folder]

    var body: some View {
        Button {
            CNHaptics.tap()
            if note.isTrashed {
                app.restore(note)
            }
            app.openNote(note)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                ZStack(alignment: .topTrailing) {
                    NotePreview(note: note)
                        .aspectRatio(0.75, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.black.opacity(note.kind == .text ? 0.07 : 0.12), lineWidth: 1)
                        )
                        .cnCardShadow(strength: 0.8)

                    if note.isTrashed {
                        Text("In Trash")
                            .font(CNFont.text(9, weight: .semibold))
                            .foregroundStyle(CNColor.onAccent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.black.opacity(0.52)))
                            .padding(8)
                    } else if note.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(CNColor.gold)
                            .frame(width: 25, height: 25)
                            .background(Circle().fill(CNColor.surface.opacity(0.94)))
                            .shadow(color: Color.black.opacity(0.10), radius: 3, y: 1)
                            .padding(8)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(note.displayTitle)
                        .font(CNFont.text(13, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4) {
                        Text(metaLine)
                            .font(CNFont.text(10.5))
                            .foregroundStyle(CNColor.tertiaryText)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .draggable(note.id.uuidString)
        .contextMenu {
            noteContextMenu(note: note, folders: folders, app: app)
        }
    }

    private var metaLine: String {
        if note.isTrashed, let trashedAt = note.trashedAt {
            return "Deleted \(trashedAt.cnRelative)"
        }
        if note.kind == .pdf {
            return "\(note.pageCount) pages"
        }
        if note.kind == .notebook {
            return note.pageCount == 1 ? "1 page" : "\(note.pageCount) pages"
        }
        return note.updatedAt.cnRelative
    }
}

struct NoteRow: View {
    @EnvironmentObject private var app: AppModel
    let note: Note
    let folders: [Folder]

    var body: some View {
        Button {
            CNHaptics.tap()
            if note.isTrashed {
                app.restore(note)
            }
            app.openNote(note)
        } label: {
            HStack(spacing: 14) {
                NoteRowThumbnail(note: note)
                    .frame(width: 54, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.black.opacity(0.09), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(note.displayTitle)
                            .font(CNFont.text(14, weight: .semibold))
                            .foregroundStyle(CNColor.ink)
                            .lineLimit(1)
                        if note.isFavorite && !note.isTrashed {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(CNColor.gold)
                        }
                    }

                    if !note.excerpt.isEmpty {
                        Text(note.excerpt)
                            .font(CNFont.text(12))
                            .foregroundStyle(CNColor.secondaryText)
                            .lineLimit(1)
                    } else {
                        Text(note.kind == .notebook ? "Handwritten notebook" : "Empty note")
                            .font(CNFont.text(12))
                            .foregroundStyle(CNColor.tertiaryText)
                    }

                    HStack(spacing: 5) {
                        Text(note.kind.shortTitle)
                        Text("·")
                        Text(note.isTrashed ? "Deleted \(note.trashedAt?.cnRelative ?? "recently")" : note.updatedAt.cnRelative)
                        if note.kind != .text {
                            Text("·")
                            Text(note.pageCount == 1 ? "1 page" : "\(note.pageCount) pages")
                        }
                    }
                    .font(CNFont.text(10))
                    .foregroundStyle(CNColor.tertiaryText)
                    .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(CNColor.tertiaryText.opacity(0.7))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .draggable(note.id.uuidString)
        .contextMenu {
            noteContextMenu(note: note, folders: folders, app: app)
        }
    }
}

struct NoteRowThumbnail: View {
    @EnvironmentObject private var app: AppModel
    let note: Note

    var body: some View {
        ZStack {
            switch note.kind {
            case .notebook:
                Color(hexString: note.coverColorHex, fallback: CNColor.accent)
                Text(String(note.displayTitle.prefix(1)).uppercased())
                    .font(CNFont.display(22, weight: .semibold))
                    .foregroundStyle(Color.contrastingText(forHex: note.coverColorHex))
            case .text:
                CNColor.paper
                VStack(alignment: .leading, spacing: 4) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(CNColor.accent.opacity(0.55))
                        .frame(width: 17, height: 2)
                    ForEach(0..<4, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(CNColor.paperLine)
                            .frame(width: index == 3 ? 22 : 30, height: 1.5)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            case .pdf:
                LocalFileImage(url: app.storage.previewURL(note.id), version: note.updatedAt)
            }
        }
        .opacity(note.isTrashed ? 0.7 : 1)
    }
}

// MARK: - Previews

struct NotePreview: View {
    @EnvironmentObject private var app: AppModel
    let note: Note

    var body: some View {
        switch note.kind {
        case .notebook:
            NotebookCoverPreview(note: note)
        case .text:
            TextNotePreview(note: note)
        case .pdf:
            LocalFileImage(url: app.storage.previewURL(note.id), version: note.updatedAt)
        }
    }
}

struct NotebookCoverPreview: View {
    let note: Note

    private var color: Color {
        Color(hexString: note.coverColorHex, fallback: CNColor.accent)
    }

    private var label: Color {
        Color.contrastingText(forHex: note.coverColorHex)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                color

                // Spine
                Rectangle()
                    .fill(Color.black.opacity(0.13))
                    .frame(width: max(5, geo.size.width * 0.035))

                // Inner frame
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(label.opacity(0.24), lineWidth: 0.8)
                    .padding(max(9, geo.size.width * 0.065))

                VStack(alignment: .leading, spacing: 0) {
                    Text("CODENOTE")
                        .font(CNFont.text(6.5, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(label.opacity(0.62))

                    Spacer(minLength: 10)

                    Text(note.displayTitle)
                        .font(CNFont.display(max(13, geo.size.width * 0.095), weight: .semibold))
                        .foregroundStyle(label.opacity(0.97))
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(0.7)

                    Spacer(minLength: 10)

                    Text(note.pageCount == 1 ? "1 PAGE" : "\(note.pageCount) PAGES")
                        .font(CNFont.text(6.5, weight: .medium))
                        .tracking(0.9)
                        .foregroundStyle(label.opacity(0.58))
                }
                .padding(.leading, max(16, geo.size.width * 0.13))
                .padding(.trailing, max(12, geo.size.width * 0.1))
                .padding(.vertical, max(16, geo.size.height * 0.075))

                label.opacity(0.78)
                    .frame(width: max(5, geo.size.width * 0.035), height: max(26, geo.size.height * 0.15))
                    .offset(x: geo.size.width - max(18, geo.size.width * 0.12), y: 0)
            }
        }
    }
}

struct TextNotePreview: View {
    let note: Note

    var body: some View {
        ZStack(alignment: .topLeading) {
            PaperBackground(template: .blank)

            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(CNColor.accent.opacity(0.8))
                    .frame(width: 24, height: 2.5)
                    .padding(.bottom, 10)

                Text(note.displayTitle)
                    .font(CNFont.display(15, weight: .semibold))
                    .foregroundStyle(CNColor.paperInk)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .minimumScaleFactor(0.8)

                Rectangle()
                    .fill(CNColor.paperLine)
                    .frame(height: 0.8)
                    .padding(.vertical, 10)

                if note.excerpt.isEmpty {
                    Text("An empty page, waiting.")
                        .font(CNFont.serif(10.5))
                        .italic()
                        .foregroundStyle(CNColor.paperSecondary)
                } else {
                    Text(note.excerpt)
                        .font(CNFont.text(9.5))
                        .foregroundStyle(CNColor.paperSecondary)
                        .lineSpacing(3)
                        .lineLimit(7)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                HStack {
                    if let tag = note.tagNames.first {
                        Text("#\(tag)")
                            .font(CNFont.text(7.5, weight: .medium))
                            .foregroundStyle(CNTagColor.color(for: tag).opacity(0.85))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(note.updatedAt.formatted(.dateTime.month(.abbreviated).day()))
                        .font(CNFont.text(7.5))
                        .foregroundStyle(CNColor.paperSecondary.opacity(0.65))
                }
            }
            .padding(15)
        }
    }
}

struct PDFPreviewFallback: View {
    var body: some View {
        ZStack {
            CNColor.paper
            VStack(spacing: 8) {
                Image(systemName: "doc.richtext")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(CNColor.paperSecondary.opacity(0.7))
                Text("PDF")
                    .font(CNFont.text(8, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(CNColor.paperSecondary.opacity(0.6))
            }
        }
    }
}

struct LocalFileImage: View {
    let url: URL
    var version: Date? = nil

    @State private var image: UIImage?
    @State private var hasLoaded = false

    var body: some View {
        ZStack {
            CNColor.paper

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if hasLoaded {
                PDFPreviewFallback()
            } else {
                ProgressView()
                    .controlSize(.small)
                    .tint(CNColor.paperSecondary)
            }
        }
        .clipped()
        .task(id: version) {
            await load()
        }
    }

    private func load() async {
        let path = url.path
        let loaded = await Task.detached(priority: .userInitiated) {
            UIImage(contentsOfFile: path)
        }.value
        await MainActor.run {
            image = loaded
            hasLoaded = true
        }
    }
}

// MARK: - Context menu

@ViewBuilder
func noteContextMenu(note: Note, folders: [Folder], app: AppModel) -> some View {
    Group {
        if note.isTrashed {
            Button {
                app.restore(note)
            } label: {
                Label("Restore", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) {
                app.deletePermanently(note)
            } label: {
                Label("Delete Permanently", systemImage: "trash.slash")
            }
        } else {
            Button {
                app.openNote(note)
            } label: {
                Label("Open", systemImage: "arrow.up.forward.app")
            }

            Button {
                app.toggleFavorite(note)
            } label: {
                Label(note.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: "star")
            }

            Button {
                app.duplicate(note)
            } label: {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }

            Menu {
                Button {
                    app.move(note, to: nil)
                } label: {
                    Label("No Folder", systemImage: note.folderID == nil ? "checkmark" : "tray")
                }
                if !folders.isEmpty {
                    Divider()
                    ForEach(folders) { folder in
                        Button {
                            app.move(note, to: folder.id)
                        } label: {
                            Label(folder.name, systemImage: note.folderID == folder.id ? "checkmark" : "folder")
                        }
                    }
                }
            } label: {
                Label("Move to Folder", systemImage: "folder")
            }

            Divider()

            Button {
                app.export(note, format: .pdf)
            } label: {
                Label("Export PDF", systemImage: "doc.richtext")
            }

            if note.kind != .text {
                Button {
                    app.export(note, format: .png, pageIndex: 0)
                } label: {
                    Label("Export First Page as Image", systemImage: "photo")
                }
            }

            Divider()

            Button(role: .destructive) {
                app.trash(note)
            } label: {
                Label("Move to Recently Deleted", systemImage: "trash")
            }
        }
    }
}
