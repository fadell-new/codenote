import Combine
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct RichTextFormatBar: View {
    @ObservedObject var controller: RichTextController
    var isEnabled = true

    @State private var showTextColors = false
    @State private var showHighlights = false
    @State private var showLinkPrompt = false
    @State private var linkDraft = ""
    @State private var showImageImporter = false
    @State private var photoItem: PhotosPickerItem?
    @State private var selectedTextColor = UIColor(hex: 0x27251F)
    @State private var selectedHighlight: UIColor? = UIColor(hex: 0xF2D98A)

    private struct Swatch: Identifiable {
        let name: String
        let color: UIColor
        var id: String { name }
    }

    private let textColors: [Swatch] = [
        Swatch(name: "Ink", color: UIColor(hex: 0x27251F)),
        Swatch(name: "Graphite", color: UIColor(hex: 0x5C574D)),
        Swatch(name: "Forest", color: UIColor(hex: 0x3A5C4E)),
        Swatch(name: "Ocean", color: UIColor(hex: 0x33505F)),
        Swatch(name: "Brick", color: UIColor(hex: 0x8C4F3D)),
        Swatch(name: "Ochre", color: UIColor(hex: 0x8A6B3A)),
        Swatch(name: "Plum", color: UIColor(hex: 0x5B435F))
    ]

    private let highlightColors: [Swatch] = [
        Swatch(name: "Butter", color: UIColor(hex: 0xF2D98A)),
        Swatch(name: "Sage", color: UIColor(hex: 0xCBE3C8)),
        Swatch(name: "Blush", color: UIColor(hex: 0xF4CCD9)),
        Swatch(name: "Sky", color: UIColor(hex: 0xCFE3F3)),
        Swatch(name: "Apricot", color: UIColor(hex: 0xF5D3A3))
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 1) {
                iconButton("arrow.uturn.backward", help: "Undo") { controller.undo() }
                    .opacity(controller.canUndo ? 1 : 0.32)
                    .disabled(!controller.canUndo)
                iconButton("arrow.uturn.forward", help: "Redo") { controller.redo() }
                    .opacity(controller.canRedo ? 1 : 0.32)
                    .disabled(!controller.canRedo)

                CNToolbarDivider()

                styleMenu

                iconButton("bold", help: "Bold") { controller.toggleBold() }
                iconButton("italic", help: "Italic") { controller.toggleItalic() }
                iconButton("underline", help: "Underline") { controller.toggleUnderline() }
                iconButton("strikethrough", help: "Strikethrough") { controller.toggleStrikethrough() }

                CNToolbarDivider()

                Button {
                    showTextColors = true
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color(uiColor: selectedTextColor))
                            .frame(width: 17, height: 17)
                        Text("A")
                            .font(.system(size: 9, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Text Colour")
                .accessibilityLabel("Text Colour")
                .popover(isPresented: $showTextColors, arrowEdge: .bottom) {
                    textColorPopover
                }

                Button {
                    showHighlights = true
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: "highlighter")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(CNColor.secondaryText)
                            .frame(width: 34, height: 34)
                        Circle()
                            .fill(selectedHighlight.map { Color(uiColor: $0) } ?? Color.clear)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(CNColor.border, lineWidth: 0.7))
                            .padding(.trailing, 8)
                            .padding(.bottom, 7)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Highlight")
                .accessibilityLabel("Highlight")
                .popover(isPresented: $showHighlights, arrowEdge: .bottom) {
                    highlightPopover
                }

                CNToolbarDivider()

                Menu {
                    Button {
                        controller.toggleBulletList()
                    } label: {
                        Label("Bulleted List", systemImage: "list.bullet")
                    }
                    Button {
                        controller.toggleNumberedList()
                    } label: {
                        Label("Numbered List", systemImage: "list.number")
                    }
                    Button {
                        controller.toggleChecklist()
                    } label: {
                        Label("Checklist", systemImage: "checklist")
                    }
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .menuOrder(.fixed)
                .help("Lists")
                .accessibilityLabel("Lists")

                Menu {
                    Button {
                        showLinkPrompt = true
                    } label: {
                        Label("Link…", systemImage: "link")
                    }
                    Button {
                        controller.insertTable()
                    } label: {
                        Label("Table", systemImage: "tablecells")
                    }
                    Button {
                        showImageImporter = true
                    } label: {
                        Label("Image from Files…", systemImage: "folder")
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .menuOrder(.fixed)
                .help("Insert")
                .accessibilityLabel("Insert")

                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Image(systemName: "photo")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Insert Photo")
                .accessibilityLabel("Insert Photo")

                Spacer(minLength: 6)

                CNToolbarDivider()

                iconButton("keyboard.chevron.compact.down", help: "Hide Keyboard") {
                    controller.dismissKeyboard()
                }
            }
            .padding(.horizontal, 6)
        }
        .frame(height: 46)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(CNColor.toolbarSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(CNColor.border, lineWidth: 1)
                )
                .cnCardShadow(strength: 0.8)
        )
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
        .alert("Add Link", isPresented: $showLinkPrompt) {
            TextField("https://example.com", text: $linkDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") {
                controller.insertLink(linkDraft)
                linkDraft = ""
            }
            Button("Cancel", role: .cancel) {
                linkDraft = ""
            }
        } message: {
            Text("Link the selected text, or add the URL at the cursor.")
        }
        .fileImporter(
            isPresented: $showImageImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer {
                    if access { url.stopAccessingSecurityScopedResource() }
                }
                if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                    controller.insertImage(image)
                }
            case .failure:
                break
            }
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    controller.insertImage(image)
                }
                photoItem = nil
            }
        }
    }

    private var styleMenu: some View {
        Menu {
            ForEach(RichTextStyle.allCases) { style in
                Button {
                    controller.applyStyle(style)
                } label: {
                    Text(style.title)
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text("Aa")
                    .font(CNFont.serif(16, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 6, weight: .bold))
            }
            .foregroundStyle(CNColor.secondaryText)
            .frame(width: 40, height: 34)
            .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .help("Text Style")
        .accessibilityLabel("Text Style")
    }

    private var textColorPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Text Colour")
                .font(CNFont.text(11, weight: .semibold))
                .foregroundStyle(CNColor.secondaryText)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 8), count: 4), spacing: 10) {
                ForEach(textColors) { swatch in
                    Button {
                        selectedTextColor = swatch.color
                        controller.applyTextColor(swatch.color)
                        showTextColors = false
                    } label: {
                        Circle()
                            .fill(Color(uiColor: swatch.color))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle().stroke(
                                    selectedTextColor == swatch.color ? CNColor.accent : Color.clear,
                                    lineWidth: 1.6
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name)
                }
            }
        }
        .padding(16)
        .frame(width: 180)
        .background(CNColor.canvas)
        .presentationCompactAdaptation(.popover)
    }

    private var highlightPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Highlight")
                .font(CNFont.text(11, weight: .semibold))
                .foregroundStyle(CNColor.secondaryText)

            HStack(spacing: 9) {
                ForEach(highlightColors) { swatch in
                    Button {
                        selectedHighlight = swatch.color
                        controller.applyHighlight(swatch.color)
                        showHighlights = false
                    } label: {
                        Circle()
                            .fill(Color(uiColor: swatch.color))
                            .frame(width: 25, height: 25)
                            .overlay(
                                Circle().stroke(
                                    selectedHighlight == swatch.color ? CNColor.accent : CNColor.border.opacity(0.5),
                                    lineWidth: 1.2
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name)
                }
            }

            Button {
                selectedHighlight = nil
                controller.applyHighlight(nil)
                showHighlights = false
            } label: {
                Text("Remove Highlight")
                    .font(CNFont.text(11, weight: .medium))
                    .foregroundStyle(CNColor.secondaryText)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(width: 230)
        .background(CNColor.canvas)
        .presentationCompactAdaptation(.popover)
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        CNIconButton(symbol: symbol, size: 15, help: help, action: action)
    }
}

private struct AttributedBox: @unchecked Sendable {
    let attributed: NSAttributedString?

    init(_ attributed: NSAttributedString?) {
        self.attributed = attributed
    }
}

struct TextNoteEditorView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var note: Note

    @StateObject private var controller = RichTextController()
    @State private var isLoading = true
    @State private var saveTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                paper
                    .frame(maxWidth: 880, maxHeight: .infinity)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                RichTextFormatBar(controller: controller, isEnabled: !isLoading)
                    .frame(maxWidth: 900)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(CNColor.canvas)
        .task {
            await loadDocument()
        }
        .onDisappear {
            saveTask?.cancel()
            flushToDisk()
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnFlushEditors)) { _ in
            flushToDisk()
        }
    }

    private var paper: some View {
        ZStack(alignment: .topLeading) {
            PaperBackground(template: .blank)

            RichTextEditorRepresentable(
                controller: controller,
                isEditable: true,
                isDark: colorScheme == .dark,
                onChange: { scheduleSave() }
            )
            .padding(.horizontal, 44)
            .padding(.top, 38)
            .padding(.bottom, 30)

            if controller.isEmpty && !isLoading {
                Text("Start writing…")
                    .font(CNFont.text(17))
                    .foregroundStyle(CNColor.paperSecondary.opacity(0.58))
                    .padding(.horizontal, 44)
                    .padding(.top, 38)
                    .allowsHitTesting(false)
            }

            if isLoading {
                ProgressView()
                    .tint(CNColor.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
        .cnCardShadow()
    }

    private func loadDocument() async {
        isLoading = true
        let store = app.richText
        let noteID = note.id
        let fallback = note.plainText

        // NSAttributedString is not Sendable on iOS, but this box is an
        // immutable snapshot created on the background queue and consumed on
        // the main actor immediately afterwards.
        let box = await Task.detached(priority: .userInitiated) {
            AttributedBox(store.load(noteID: noteID))
        }.value
        let loaded = box.attributed

        if let loaded {
            controller.setDocument(loaded)
        } else if !fallback.isEmpty {
            controller.setDocument(
                NSAttributedString(
                    string: fallback,
                    attributes: RichTextStore.bodyAttributes()
                )
            )
        } else {
            controller.setDocument(NSAttributedString(string: ""))
        }
        isLoading = false
    }

    private func scheduleSave() {
        guard !isLoading else { return }
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            saveNow()
        }
    }

    private func saveNow() {
        guard !isLoading else { return }
        let document = controller.document
        note.plainText = document.string
        note.updatedAt = Date()
        app.richText.save(document, noteID: note.id)
        app.saveContext()
    }

    private func flushToDisk() {
        guard !isLoading else { return }
        let document = controller.document
        note.plainText = document.string
        note.updatedAt = Date()
        try? app.richText.saveImmediately(document, noteID: note.id)
        app.saveContext()
    }
}
