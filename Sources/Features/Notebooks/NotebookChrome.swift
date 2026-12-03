import SwiftUI

struct NotebookPageRailView: View {
    let note: Note
    let currentPageID: UUID?
    let version: Int
    let onSelect: (UUID) -> Void
    let onAdd: () -> Void
    let onManage: () -> Void
    let onDuplicate: (Page) -> Void
    let onDelete: (Page) -> Void
    let onTemplate: (Page, PaperTemplate) -> Void
    let onExport: (Page, Int) -> Void

    private var pages: [Page] { note.sortedPages }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Pages")
                    .font(CNFont.text(11, weight: .semibold))
                    .foregroundStyle(CNColor.secondaryText)

                Spacer()

                CNIconButton(symbol: "plus", size: 11, help: "Add Page") {
                    onAdd()
                }
                CNIconButton(symbol: "rectangle.stack", size: 11, help: "Manage Pages") {
                    onManage()
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 11)
            .padding(.bottom, 8)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(pages) { page in
                        pageItem(page, index: pages.firstIndex(where: { $0.id == page.id }) ?? 0)
                    }

                    Button {
                        onAdd()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 9, weight: .bold))
                            Text("Add Page")
                                .font(CNFont.text(10.5, weight: .medium))
                        }
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(CNColor.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .frame(width: 144)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(CNColor.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(CNColor.border, lineWidth: 1)
                )
        )
        .padding(.vertical, 12)
        .padding(.trailing, 16)
    }

    private func pageItem(_ page: Page, index: Int) -> some View {
        let selected = currentPageID == page.id
        return Button {
            CNHaptics.selection()
            onSelect(page.id)
        } label: {
            VStack(spacing: 5) {
                NotebookPageThumbnail(
                    noteID: note.id,
                    page: page,
                    version: version,
                    size: CGSize(width: 92, height: 130)
                )
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(selected ? CNColor.accent : CNColor.border, lineWidth: selected ? 1.8 : 0.8)
                )
                .shadow(color: Color.black.opacity(selected ? 0.14 : 0.06), radius: 4, y: 2)

                Text("\(index + 1)")
                    .font(CNFont.mono(9, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CNColor.accent : CNColor.tertiaryText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                onDuplicate(page)
            } label: {
                Label("Duplicate Page", systemImage: "plus.square.on.square")
            }

            Menu {
                ForEach(PaperTemplate.allCases) { template in
                    Button {
                        onTemplate(page, template)
                    } label: {
                        Label(
                            template.title,
                            systemImage: page.template == template ? "checkmark" : template.symbol
                        )
                    }
                }
            } label: {
                Label("Change Paper", systemImage: "doc.plaintext")
            }

            Button {
                onExport(page, index)
            } label: {
                Label("Export Page as Image", systemImage: "photo")
            }

            Divider()

            Button(role: .destructive) {
                onDelete(page)
            } label: {
                Label("Delete Page", systemImage: "trash")
            }
        }
    }
}

struct PageManagerSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Bindable var note: Note
    let currentPageID: UUID?
    let version: Int
    let onSelect: (UUID) -> Void
    let onAdd: () -> Void
    let onDuplicate: (Page) -> Void
    let onDelete: (Page) -> Void
    let onTemplate: (Page, PaperTemplate) -> Void
    let onReorder: (IndexSet, Int) -> Void

    @State private var editMode: EditMode = .inactive

    private var pages: [Page] { note.sortedPages }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pages")
                        .font(CNFont.display(22, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                    Text("\(pages.count) \(pages.count == 1 ? "page" : "pages") · drag to reorder")
                        .font(CNFont.text(11.5))
                        .foregroundStyle(CNColor.secondaryText)
                }

                Spacer()

                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        editMode = editMode == .active ? .inactive : .active
                    }
                } label: {
                    Text(editMode == .active ? "Done" : "Reorder")
                        .font(CNFont.text(12, weight: .medium))
                        .foregroundStyle(CNColor.secondaryText)
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(CNColor.surface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(CNColor.border, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)

                CNIconButton(symbol: "xmark", size: 13, help: "Close") {
                    dismiss()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 12)

            List {
                ForEach(pages) { page in
                    pageRow(page)
                        .listRowBackground(CNColor.canvas)
                        .listRowSeparatorTint(CNColor.separator)
                        .listRowInsets(EdgeInsets(top: 7, leading: 22, bottom: 7, trailing: 22))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                onDelete(page)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                onDuplicate(page)
                            } label: {
                                Label("Duplicate", systemImage: "plus.square.on.square")
                            }
                            .tint(CNColor.accent)
                        }
                }
                .onMove { source, destination in
                    onReorder(source, destination)
                }
                .onDelete { offsets in
                    let ordered = pages
                    for index in offsets.reversed() where ordered.indices.contains(index) {
                        onDelete(ordered[index])
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, $editMode)

            Button {
                onAdd()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("Add Page")
                        .font(CNFont.text(13, weight: .semibold))
                }
            }
            .buttonStyle(CNPrimaryButtonStyle(compact: true))
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .background(CNColor.canvas)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func pageRow(_ page: Page) -> some View {
        let index = (pages.firstIndex(where: { $0.id == page.id }) ?? 0) + 1
        let selected = currentPageID == page.id

        return HStack(spacing: 13) {
            Button {
                onSelect(page.id)
                dismiss()
            } label: {
                HStack(spacing: 13) {
                    NotebookPageThumbnail(
                        noteID: note.id,
                        page: page,
                        version: version,
                        size: CGSize(width: 46, height: 65)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(selected ? CNColor.accent : CNColor.border, lineWidth: selected ? 1.5 : 0.8)
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text("Page \(index)")
                                .font(CNFont.text(13, weight: .semibold))
                                .foregroundStyle(CNColor.ink)
                            if selected {
                                Text("CURRENT")
                                    .font(CNFont.text(7.5, weight: .semibold))
                                    .tracking(0.7)
                                    .foregroundStyle(CNColor.accent)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(CNColor.accentSoft))
                            }
                        }
                        Text(page.template.title)
                            .font(CNFont.text(11))
                            .foregroundStyle(CNColor.tertiaryText)
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Menu {
                    ForEach(PaperTemplate.allCases) { template in
                        Button {
                            onTemplate(page, template)
                        } label: {
                            Label(
                                template.title,
                                systemImage: page.template == template ? "checkmark" : template.symbol
                            )
                        }
                    }
                } label: {
                    Label("Change Paper", systemImage: "doc.plaintext")
                }

                Button {
                    onDuplicate(page)
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }

                Button(role: .destructive) {
                    onDelete(page)
                } label: {
                    Label("Delete Page", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .menuOrder(.fixed)
        }
    }
}
