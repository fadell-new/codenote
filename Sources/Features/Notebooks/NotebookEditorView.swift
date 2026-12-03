import Combine
import SwiftUI

struct NotebookEditorView: View {
    @EnvironmentObject private var app: AppModel
    @Bindable var note: Note

    @StateObject private var tools = DrawingTools()
    @StateObject private var canvasController = DrawingCanvasController()

    @State private var selectedPageID: UUID?
    @State private var showRail = true
    @State private var showManager = false
    @State private var showClearConfirm = false
    @State private var thumbnailVersion = 0
    @State private var totalWidth: CGFloat = 1000

    private var pages: [Page] { note.sortedPages }

    private var currentPage: Page? {
        if let selectedPageID,
           let match = pages.first(where: { $0.id == selectedPageID }) {
            return match
        }
        return pages.first
    }

    private var currentIndex: Int {
        guard let currentPage else { return 0 }
        return pages.firstIndex(where: { $0.id == currentPage.id }) ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                HStack(spacing: 0) {
                    stage
                    if showRail && geo.size.width > 900 {
                        NotebookPageRailView(
                            note: note,
                            currentPageID: currentPage?.id,
                            version: thumbnailVersion,
                            onSelect: selectPage,
                            onAdd: addPage,
                            onManage: { showManager = true },
                            onDuplicate: duplicatePage,
                            onDelete: deletePage,
                            onTemplate: setTemplate,
                            onExport: exportPage
                        )
                    }
                }
                .onAppear {
                    totalWidth = geo.size.width
                    if selectedPageID == nil { selectedPageID = pages.first?.id }
                }
                .onChange(of: geo.size.width) { _, width in
                    totalWidth = width
                }
            }

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                DrawingToolbar(
                    tools: tools,
                    controller: canvasController,
                    isEnabled: currentPage != nil,
                    onClear: { showClearConfirm = true }
                )
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .background(CNColor.canvas)
        .sheet(isPresented: $showManager) {
            PageManagerSheet(
                note: note,
                currentPageID: currentPage?.id,
                version: thumbnailVersion,
                onSelect: selectPage,
                onAdd: addPage,
                onDuplicate: duplicatePage,
                onDelete: deletePage,
                onTemplate: setTemplate,
                onReorder: reorderPages
            )
            .environmentObject(app)
        }
        .alert("Clear this page?", isPresented: $showClearConfirm) {
            Button("Clear Page", role: .destructive) {
                canvasController.clear()
                if let page = currentPage {
                    refreshThumbnail(page)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every stroke on page \(currentIndex + 1) will be removed. Other pages are untouched.")
        }
        .onAppear {
            if selectedPageID == nil { selectedPageID = pages.first?.id }
        }
        .onChange(of: note.pages.count) { _, _ in
            if let selectedPageID, pages.contains(where: { $0.id == selectedPageID }) {
                return
            }
            selectedPageID = pages.first?.id
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnFlushEditors)) { _ in
            canvasController.flushSynchronously()
        }
        .onDisappear {
            canvasController.flushSynchronously()
        }
    }

    private var stage: some View {
        VStack(spacing: 0) {
            topControls
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 2)

            GeometryReader { geo in
                let scale = pageScale(for: geo.size)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    if let currentPage {
                        scaledPage(currentPage, scale: scale)
                    } else {
                        noPages
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CNColor.canvas)
    }

    private var topControls: some View {
        HStack {
            Spacer(minLength: 0)

            HStack(spacing: 0) {
                CNIconButton(symbol: "chevron.left", size: 11, help: "Previous Page") {
                    movePage(by: -1)
                }
                .opacity(currentIndex > 0 ? 1 : 0.28)
                .disabled(currentIndex <= 0)

                Text(currentPage == nil ? "0 / 0" : "\(currentIndex + 1) / \(pages.count)")
                    .font(CNFont.mono(11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 48)

                CNIconButton(symbol: "chevron.right", size: 11, help: "Next Page") {
                    movePage(by: 1)
                }
                .opacity(currentIndex < pages.count - 1 ? 1 : 0.28)
                .disabled(currentIndex >= pages.count - 1)

                Rectangle()
                    .fill(CNColor.border)
                    .frame(width: 1, height: 17)
                    .padding(.horizontal, 2)

                Menu {
                    ForEach(PaperTemplate.allCases) { template in
                        Button {
                            if let page = currentPage {
                                setTemplate(page, template)
                            }
                        } label: {
                            Label(
                                template.title,
                                systemImage: currentPage?.template == template ? "checkmark" : template.symbol
                            )
                        }
                    }
                } label: {
                    Image(systemName: "doc.plaintext")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(CNColor.secondaryText)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .menuOrder(.fixed)
                .help("Paper")
                .accessibilityLabel("Paper")

                CNIconButton(
                    symbol: "rectangle.split.2x1",
                    size: 12,
                    active: showRail && totalWidth > 900,
                    help: "Page Panel"
                ) {
                    toggleRail()
                }

                CNIconButton(symbol: "plus", size: 12, help: "Add Page") {
                    addPage()
                }

                CNIconButton(symbol: "rectangle.stack", size: 12, help: "Manage Pages") {
                    showManager = true
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
                    .cnCardShadow(strength: 0.7)
            )

            Spacer(minLength: 0)
        }
    }

    private var noPages: some View {
        EmptyStateView(
            symbol: "doc",
            title: "No pages yet",
            message: "Add a page to start writing.",
            primaryTitle: "Add Page",
            primaryAction: addPage
        )
    }

    private func scaledPage(_ page: Page, scale: CGFloat) -> some View {
        ZStack {
            pageContent(page)
                .frame(width: CNMetrics.pageLogicalSize.width, height: CNMetrics.pageLogicalSize.height)
                .scaleEffect(scale, anchor: .center)
        }
        .frame(
            width: CNMetrics.pageLogicalSize.width * scale,
            height: CNMetrics.pageLogicalSize.height * scale
        )
        .shadow(color: Color.black.opacity(0.17), radius: 20, x: 0, y: 10)
        .overlay(
            Rectangle()
                .stroke(Color.black.opacity(0.07), lineWidth: 0.8)
        )
    }

    private func pageContent(_ page: Page) -> some View {
        ZStack(alignment: .topLeading) {
            PaperBackground(template: page.template)

            DrawingCanvasView(
                noteID: note.id,
                drawingKey: page.drawingKey(for: note.id),
                pageSize: CNMetrics.pageLogicalSize,
                tools: tools,
                controller: canvasController,
                drawings: app.drawings,
                pencilOnly: app.pencilOnly,
                isDrawingEnabled: tools.tool != .shape,
                onChange: { drawingDidSave(pageID: page.id) }
            )
            .frame(width: CNMetrics.pageLogicalSize.width, height: CNMetrics.pageLogicalSize.height)
            .id(page.id)

            if tools.tool == .shape {
                ShapeDrawingOverlay(
                    kind: tools.shape,
                    color: tools.color,
                    width: max(1.2, tools.width * 0.85)
                ) { strokes in
                    canvasController.addStrokes(strokes)
                }
                .frame(width: CNMetrics.pageLogicalSize.width, height: CNMetrics.pageLogicalSize.height)
            }
        }
        .clipped()
    }

    private func pageScale(for size: CGSize) -> CGFloat {
        let horizontal = (size.width - 84) / CNMetrics.pageLogicalSize.width
        let vertical = (size.height - 20) / CNMetrics.pageLogicalSize.height
        return max(0.18, min(horizontal, vertical, 1.08))
    }

    private func selectPage(_ id: UUID) {
        withAnimation(.easeOut(duration: 0.14)) {
            selectedPageID = id
        }
    }

    private func movePage(by offset: Int) {
        let target = currentIndex + offset
        guard pages.indices.contains(target) else { return }
        selectPage(pages[target].id)
    }

    private func addPage() {
        if let page = app.addPage(to: note) {
            selectedPageID = page.id
            thumbnailVersion += 1
        }
    }

    private func duplicatePage(_ page: Page) {
        if let copy = app.duplicatePage(page, from: note) {
            PageThumbnailCache.invalidate(noteID: note.id, pageID: page.id)
            selectedPageID = copy.id
            thumbnailVersion += 1
        }
    }

    private func deletePage(_ page: Page) {
        let deletingCurrent = currentPage?.id == page.id
        app.deletePage(page, from: note)
        PageThumbnailCache.invalidate(noteID: note.id, pageID: page.id)
        thumbnailVersion += 1
        if deletingCurrent {
            selectedPageID = note.sortedPages.first?.id
        }
    }

    private func setTemplate(_ page: Page, _ template: PaperTemplate) {
        app.setTemplate(template, for: page)
        refreshThumbnail(page)
    }

    private func reorderPages(_ source: IndexSet, _ destination: Int) {
        app.movePages(in: note, from: source, to: destination)
        thumbnailVersion += 1
    }

    private func exportPage(_ page: Page, index: Int) {
        canvasController.flushSynchronously()
        app.export(note, format: .png, pageIndex: index)
    }

    private func toggleRail() {
        if totalWidth < 900 {
            showManager = true
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                showRail.toggle()
            }
        }
    }

    private func drawingDidSave(pageID: UUID) {
        PageThumbnailCache.invalidate(noteID: note.id, pageID: pageID)
        thumbnailVersion += 1
        note.updatedAt = Date()
        app.saveContext()
    }

    private func refreshThumbnail(_ page: Page) {
        PageThumbnailCache.invalidate(noteID: note.id, pageID: page.id)
        thumbnailVersion += 1
        note.updatedAt = Date()
        app.saveContext()
    }
}
