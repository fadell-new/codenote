import SwiftData
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var app: AppModel
    @Query(sort: \Note.updatedAt, order: .reverse) private var notes: [Note]
    @Query(sort: \Folder.sortIndex) private var folders: [Folder]

    @State private var folderTarget: FolderEditorTarget?
    @State private var tagTarget: TagEditorTarget?
    @State private var folderToDelete: Folder?
    @State private var tagToDelete: String?

    private var activeNotes: [Note] { notes.filter { !$0.isTrashed } }
    private var recentCount: Int {
        let cutoff = Date().addingTimeInterval(-30 * 24 * 60 * 60)
        return activeNotes.filter { $0.updatedAt > cutoff }.count
    }
    private var favoriteCount: Int { activeNotes.filter(\.isFavorite).count }
    private var trashCount: Int { notes.filter(\.isTrashed).count }

    private var sortedFolders: [Folder] {
        folders.sorted { lhs, rhs in
            if lhs.sortIndex == rhs.sortIndex { return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending }
            return lhs.sortIndex < rhs.sortIndex
        }
    }

    private var sidebarTags: [SidebarTag] {
        var counts: [String: Int] = [:]
        for note in activeNotes {
            for tag in note.tagNames {
                counts[tag, default: 0] += 1
            }
        }
        return counts
            .map { SidebarTag(name: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                }
                return lhs.count > rhs.count
            }
    }

    private func count(for folder: Folder) -> Int {
        activeNotes.filter { $0.folderID == folder.id }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            newNoteControls
            CNDivider()
                .padding(.horizontal, 18)
                .padding(.bottom, 4)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    librarySection
                    foldersSection
                    tagsSection
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 20)
            }

            footer
        }
        .background(CNColor.sidebar.ignoresSafeArea())
        .sheet(item: $folderTarget) { target in
            FolderEditorSheet(folder: target.folder)
                .environmentObject(app)
        }
        .sheet(item: $tagTarget) { target in
            TagEditorSheet(name: target.name)
                .environmentObject(app)
        }
        .confirmationDialog(
            "Delete “\(folderToDelete?.name ?? "folder")”?",
            isPresented: Binding(
                get: { folderToDelete != nil },
                set: { if !$0 { folderToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Folder", role: .destructive) {
                if let folderToDelete { app.deleteFolder(folderToDelete) }
                folderToDelete = nil
            }
            Button("Cancel", role: .cancel) { folderToDelete = nil }
        } message: {
            Text("The notes inside will stay in All Notes.")
        }
        .confirmationDialog(
            "Remove tag “\(tagToDelete ?? "")”?",
            isPresented: Binding(
                get: { tagToDelete != nil },
                set: { if !$0 { tagToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove Tag", role: .destructive) {
                if let tagToDelete { app.deleteTag(tagToDelete) }
                tagToDelete = nil
            }
            Button("Cancel", role: .cancel) { tagToDelete = nil }
        } message: {
            Text("The tag is removed from every note. The notes themselves are kept.")
        }
    }

    private var header: some View {
        HStack(spacing: 11) {
            CodenoteMark(size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text("Codenote")
                    .font(CNFont.display(20, weight: .semibold))
                    .foregroundStyle(CNColor.ink)
                Text("A quiet workspace")
                    .font(CNFont.text(10.5))
                    .foregroundStyle(CNColor.tertiaryText)
            }
            Spacer(minLength: 4)
            CNIconButton(symbol: "sidebar.left", size: 13, help: "Hide Sidebar") {
                app.columnVisibility = .detailOnly
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private var newNoteControls: some View {
        HStack(spacing: 8) {
            Button {
                app.createTextNote()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .semibold))
                    Text("New Note")
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(CNPrimaryButtonStyle())

            Menu {
                Button {
                    app.showNewNotebook = true
                } label: {
                    Label("New Notebook…", systemImage: "book.closed")
                }
                Button {
                    app.showPDFImporter = true
                } label: {
                    Label("Import PDF…", systemImage: "doc.badge.plus")
                }
                Divider()
                Button {
                    folderTarget = FolderEditorTarget(folder: nil)
                } label: {
                    Label("New Folder…", systemImage: "folder.badge.plus")
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(CNColor.onAccent)
                    .frame(width: 34, height: 37)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(CNColor.accentDeep)
                    )
            }
            .menuOrder(.fixed)
            .accessibilityLabel("More ways to create")
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 3) {
            SectionLabel(title: "Library")
                .padding(.horizontal, 10)
                .padding(.bottom, 3)

            SidebarRow(
                title: "All Notes",
                symbol: "square.grid.2x2",
                count: activeNotes.count,
                selected: app.filter == .all
            ) {
                select(.all)
            }

            SidebarRow(
                title: "Recent",
                symbol: "clock",
                count: recentCount,
                selected: app.filter == .recent
            ) {
                select(.recent)
            }

            SidebarRow(
                title: "Favorites",
                symbol: "star",
                count: favoriteCount,
                selected: app.filter == .favorites
            ) {
                select(.favorites)
            }
        }
    }

    private var foldersSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            SectionLabel(
                title: "Folders",
                trailing: AnyView(
                    Button {
                        folderTarget = FolderEditorTarget(folder: nil)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(CNColor.tertiaryText)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("New Folder")
                )
            )
            .padding(.horizontal, 10)
            .padding(.bottom, 3)

            if sortedFolders.isEmpty {
                Text("Create a folder to keep related notes together.")
                    .font(CNFont.text(11.5))
                    .foregroundStyle(CNColor.tertiaryText)
                    .lineSpacing(2)
                    .padding(.horizontal, 10)
                    .padding(.top, 2)
            } else {
                ForEach(sortedFolders) { folder in
                    DroppableFolderRow(
                        folder: folder,
                        count: count(for: folder),
                        selected: app.filter == .folder(folder.id),
                        allNotes: notes
                    ) {
                        select(.folder(folder.id))
                    }
                    .contextMenu {
                        Button {
                            folderTarget = FolderEditorTarget(folder: folder)
                        } label: {
                            Label("Rename or Restyle", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            folderToDelete = folder
                        } label: {
                            Label("Delete Folder", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            SectionLabel(title: "Tags")
                .padding(.horizontal, 10)
                .padding(.bottom, 3)

            if sidebarTags.isEmpty {
                Text("Add tags from a note's ••• menu.")
                    .font(CNFont.text(11.5))
                    .foregroundStyle(CNColor.tertiaryText)
                    .lineSpacing(2)
                    .padding(.horizontal, 10)
                    .padding(.top, 2)
            } else {
                ForEach(sidebarTags) { tag in
                    SidebarRow(
                        title: tag.name,
                        symbol: "tag",
                        count: tag.count,
                        selected: app.filter == .tag(tag.name)
                    ) {
                        select(.tag(tag.name))
                    }
                    .contextMenu {
                        Button {
                            tagTarget = TagEditorTarget(name: tag.name)
                        } label: {
                            Label("Rename Tag", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            tagToDelete = tag.name
                        } label: {
                            Label("Remove Tag", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 2) {
            CNDivider()
                .padding(.horizontal, 18)

            SidebarRow(
                title: "Recently Deleted",
                symbol: "trash",
                count: trashCount,
                selected: app.filter.isTrash
            ) {
                select(.trash)
            }

            SidebarRow(
                title: "Settings",
                symbol: "gearshape",
                selected: app.path == [.settings]
            ) {
                app.openSettings()
            }

            HStack(spacing: 5) {
                Image(systemName: "lock")
                    .font(.system(size: 9, weight: .medium))
                Text("On this iPad · Offline")
                    .font(CNFont.text(10))
            }
            .foregroundStyle(CNColor.tertiaryText)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 12)
    }

    private func select(_ filter: LibraryFilter) {
        CNHaptics.selection()
        app.filter = filter
    }
}

struct SidebarTag: Identifiable {
    let name: String
    let count: Int
    var id: String { name }
}

struct FolderEditorTarget: Identifiable {
    let id = UUID()
    let folder: Folder?
}

struct TagEditorTarget: Identifiable {
    let id = UUID()
    let name: String
}

private struct DroppableFolderRow: View {
    @EnvironmentObject private var app: AppModel
    let folder: Folder
    let count: Int
    let selected: Bool
    let allNotes: [Note]
    let action: () -> Void

    @State private var isTargeted = false

    var body: some View {
        SidebarRow(
            title: folder.name,
            dotColor: Color(hexString: folder.colorHex),
            count: count,
            selected: selected,
            action: action
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(CNColor.accent.opacity(isTargeted ? 0.8 : 0), lineWidth: 1.2)
        )
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isTargeted ? CNColor.accentWash : Color.clear)
        )
        .dropDestination(for: String.self) { items, _ in
            guard let value = items.first,
                  let id = UUID(uuidString: value),
                  let note = allNotes.first(where: { $0.id == id && !$0.isTrashed }) else {
                return false
            }
            app.move(note, to: folder.id)
            CNHaptics.success()
            return true
        } isTargeted: { targeted in
            withAnimation(.easeOut(duration: 0.12)) {
                isTargeted = targeted
            }
        }
    }
}

struct FolderEditorSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    let folder: Folder?

    @State private var name: String
    @State private var colorHex: String
    @FocusState private var nameFocused: Bool

    init(folder: Folder?) {
        self.folder = folder
        _name = State(initialValue: folder?.name ?? "")
        _colorHex = State(initialValue: folder?.colorHex ?? CoverPalette.defaultFolder.hex)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(
                title: folder == nil ? "New Folder" : "Folder",
                subtitle: folder == nil ? "Give this shelf a name." : "Rename it or choose a new colour.",
                close: { dismiss() }
            )

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Name")
                        .font(CNFont.text(11, weight: .semibold))
                        .foregroundStyle(CNColor.secondaryText)
                    TextField("e.g. Research", text: $name)
                        .font(CNFont.text(16))
                        .textFieldStyle(.plain)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .padding(.horizontal, 13)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(CNColor.field)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(nameFocused ? CNColor.accent : CNColor.border, lineWidth: 1)
                                )
                        )
                }

                VStack(alignment: .leading, spacing: 9) {
                    Text("Colour")
                        .font(CNFont.text(11, weight: .semibold))
                        .foregroundStyle(CNColor.secondaryText)

                    HStack(spacing: 10) {
                        ForEach(CoverPalette.folderColors) { colour in
                            Button {
                                colorHex = colour.hex
                                CNHaptics.selection()
                            } label: {
                                Circle()
                                    .fill(Color(hexString: colour.hex))
                                    .frame(width: 29, height: 29)
                                    .overlay(
                                        Circle()
                                            .stroke(CNColor.surface, lineWidth: 2)
                                            .padding(2)
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(colorHex == colour.hex ? CNColor.accent : Color.clear, lineWidth: 1.6)
                                    )
                                    .overlay {
                                        if colorHex == colour.hex {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(Color.contrastingText(forHex: colour.hex))
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(colour.name)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(CNSecondaryButtonStyle(compact: true))
                Button {
                    save()
                } label: {
                    Text(folder == nil ? "Create Folder" : "Save")
                }
                .buttonStyle(CNPrimaryButtonStyle(compact: true))
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.5)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 22)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                nameFocused = true
            }
        }
    }

    private func save() {
        guard canSave else { return }
        if let folder {
            folder.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            folder.colorHex = colorHex
            app.saveContext()
        } else if app.createFolder(name: name, colorHex: colorHex) == nil {
            return
        }
        dismiss()
    }
}

struct TagEditorSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let name: String

    @State private var draft: String
    @FocusState private var focused: Bool

    init(name: String) {
        self.name = name
        _draft = State(initialValue: name)
    }

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(
                title: "Rename Tag",
                subtitle: "Updates the tag on every note that uses it.",
                close: { dismiss() }
            )

            TextField("Tag name", text: $draft)
                .font(CNFont.text(16))
                .textFieldStyle(.plain)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(.horizontal, 13)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(CNColor.field)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(focused ? CNColor.accent : CNColor.border, lineWidth: 1)
                        )
                )
                .padding(.horizontal, 24)

            Spacer(minLength: 0)

            HStack {
                Button(role: .destructive) {
                    app.deleteTag(name)
                    dismiss()
                } label: {
                    Text("Remove Tag")
                        .font(CNFont.text(13, weight: .medium))
                        .foregroundStyle(CNColor.danger)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(CNSecondaryButtonStyle(compact: true))
                Button("Save") { save() }
                    .buttonStyle(CNPrimaryButtonStyle(compact: true))
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 22)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(280)])
        .presentationDragIndicator(.visible)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focused = true
            }
        }
    }

    private func save() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        app.renameTag(name, to: trimmed)
        dismiss()
    }
}
