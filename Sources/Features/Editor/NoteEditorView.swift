import SwiftData
import SwiftUI

struct NoteEditorView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Bindable var note: Note
    @Query(sort: \Folder.sortIndex) private var folders: [Folder]

    @State private var showTags = false
    @State private var deleted = false
    @State private var titleSaveTask: Task<Void, Never>?
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            editor
        }
        .background(CNColor.canvas)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showTags) {
            TagsEditorSheet(note: note)
                .environmentObject(app)
        }
        .onDisappear {
            titleSaveTask?.cancel()
            guard !deleted else { return }
            NotificationCenter.default.post(name: .cnFlushEditors, object: nil)
            app.ensureTitle(for: note)
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                CNIconButton(symbol: "chevron.left", size: 14, help: "Back to Library") {
                    close()
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(CNColor.accentSoft)
                    Image(systemName: note.kind.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CNColor.accent)
                }
                .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 1) {
                    TextField("Untitled", text: $note.title)
                        .font(CNFont.display(18, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                        .textFieldStyle(.plain)
                        .focused($titleFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            app.ensureTitle(for: note)
                            titleFocused = false
                        }
                        .onChange(of: note.title) { _, _ in
                            note.updatedAt = Date()
                            scheduleTitleSave()
                        }

                    Text(subtitle)
                        .font(CNFont.text(10.5))
                        .foregroundStyle(CNColor.tertiaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                CNIconButton(
                    symbol: "tag",
                    size: 14,
                    active: !note.tagNames.isEmpty,
                    help: "Tags"
                ) {
                    showTags = true
                }

                CNIconButton(
                    symbol: note.isFavorite ? "star.fill" : "star",
                    size: 14,
                    help: note.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                    foreground: note.isFavorite ? CNColor.gold : nil
                ) {
                    app.toggleFavorite(note)
                }

                Menu {
                    noteMenu
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(width: 34, height: 34)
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
                .accessibilityLabel("More")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)

            CNDivider()
        }
        .background(CNColor.canvas)
    }

    @ViewBuilder
    private var editor: some View {
        switch note.kind {
        case .text:
            TextNoteEditorView(note: note)
        case .notebook:
            NotebookEditorView(note: note)
        case .pdf:
            PDFEditorView(note: note)
        }
    }

    @ViewBuilder
    private var noteMenu: some View {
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

        Button {
            showTags = true
        } label: {
            Label("Tags…", systemImage: "tag")
        }

        Button {
            app.duplicate(note)
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }

        Divider()

        Button {
            app.export(note, format: .pdf)
        } label: {
            Label("Export PDF…", systemImage: "doc.richtext")
        }

        if note.kind != .text {
            Button {
                let index = 0
                app.export(note, format: .png, pageIndex: index)
            } label: {
                Label("Export First Page as Image…", systemImage: "photo")
            }
        }

        Divider()

        Button(role: .destructive) {
            deleted = true
            app.trash(note)
            dismiss()
        } label: {
            Label("Move to Recently Deleted", systemImage: "trash")
        }
    }

    private var subtitle: String {
        var parts: [String] = [note.kind.shortTitle]
        if note.kind != .text {
            let count = note.pageCount
            parts.append(count == 1 ? "1 page" : "\(count) pages")
        }
        parts.append("Edited \(note.updatedAt.cnRelative)")
        if !note.tagNames.isEmpty {
            parts.append(note.tagNames.map { "#\($0)" }.joined(separator: " "))
        }
        return parts.joined(separator: " · ")
    }

    private func scheduleTitleSave() {
        titleSaveTask?.cancel()
        titleSaveTask = Task {
            try? await Task.sleep(nanoseconds: 550_000_000)
            guard !Task.isCancelled else { return }
            app.saveContext()
        }
    }

    private func close() {
        titleFocused = false
        app.ensureTitle(for: note)
        dismiss()
    }
}
