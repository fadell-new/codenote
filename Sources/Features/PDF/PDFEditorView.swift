import Combine
import SwiftUI
import UIKit

struct PDFEditorView: View {
    @EnvironmentObject private var app: AppModel
    @Bindable var note: Note

    @StateObject private var tools = DrawingTools()
    @StateObject private var canvasController = DrawingCanvasController()

    @State private var pdfTool: PDFTool = .pen
    @State private var pageCount = 0
    @State private var currentIndex = 0
    @State private var logicalSize = CNMetrics.pageLogicalSize
    @State private var pageImage: UIImage?
    @State private var isLoadingPage = true

    @State private var textAnnotations: [PDFTextAnnotation] = []
    @State private var showTextPrompt = false
    @State private var textDraft = ""
    @State private var pendingTextPoint: CGPoint?

    @State private var showRail = true
    @State private var totalWidth: CGFloat = 1000
    @State private var didBootstrap = false

    private var currentTextAnnotations: [PDFTextAnnotation] {
        textAnnotations.filter { $0.pageIndex == currentIndex }
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                HStack(spacing: 0) {
                    stage
                    if showRail && geo.size.width > 760 {
                        PDFPageRailView(
                            noteID: note.id,
                            pageCount: pageCount,
                            currentIndex: currentIndex,
                            onSelect: selectPage
                        )
                        .environmentObject(app)
                    }
                }
                .onAppear {
                    totalWidth = geo.size.width
                }
                .onChange(of: geo.size.width) { _, width in
                    totalWidth = width
                }
            }

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                PDFToolbar(
                    tools: tools,
                    controller: canvasController,
                    tool: $pdfTool,
                    onClearInk: {
                        canvasController.clear()
                    },
                    onExportPage: exportCurrentPage
                )
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .background(CNColor.canvas)
        .onAppear {
            guard !didBootstrap else { return }
            didBootstrap = true
            bootstrap()
        }
        .task(id: "\(pageCount)-\(currentIndex)") {
            await loadPage()
        }
        .alert("Add Text", isPresented: $showTextPrompt) {
            TextField("Type your text", text: $textDraft)
            Button("Add") {
                addText()
            }
            Button("Cancel", role: .cancel) {
                pendingTextPoint = nil
                textDraft = ""
            }
        } message: {
            Text("The text is placed above the PDF page and included in exports.")
        }
        .onReceive(NotificationCenter.default.publisher(for: .cnFlushEditors)) { _ in
            canvasController.flushSynchronously()
        }
        .onDisappear {
            canvasController.flushSynchronously()
            if !note.isTrashed {
                app.refreshPDFPreview(note)
            }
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
                    if pageCount > 0 {
                        scaledPage(scale: scale)
                    } else {
                        EmptyStateView(
                            symbol: "doc",
                            title: "Nothing to display",
                            message: "The PDF for this note could not be found.",
                            primaryTitle: "Back to Library",
                            primaryAction: { app.dismissToLibrary() }
                        )
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CNColor.canvas)
        .overlay(alignment: .bottom) {
            if pdfTool == .text && pageCount > 0 {
                Text("Tap the page to place text · long-press a text box to delete")
                    .font(CNFont.text(10.5, weight: .medium))
                    .foregroundStyle(CNColor.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(CNColor.surface)
                            .overlay(Capsule().stroke(CNColor.border, lineWidth: 1))
                    )
                    .padding(.bottom, 10)
                    .allowsHitTesting(false)
            }
        }
    }

    private var topControls: some View {
        HStack {
            Spacer(minLength: 0)

            HStack(spacing: 0) {
                CNIconButton(symbol: "chevron.left", size: 11, help: "Previous Page") {
                    selectPage(currentIndex - 1)
                }
                .opacity(currentIndex > 0 ? 1 : 0.28)
                .disabled(currentIndex <= 0)

                Text(pageCount == 0 ? "0 / 0" : "\(currentIndex + 1) / \(pageCount)")
                    .font(CNFont.mono(11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 52)

                CNIconButton(symbol: "chevron.right", size: 11, help: "Next Page") {
                    selectPage(currentIndex + 1)
                }
                .opacity(currentIndex < pageCount - 1 ? 1 : 0.28)
                .disabled(currentIndex >= pageCount - 1)

                if totalWidth > 760 {
                    Rectangle()
                        .fill(CNColor.border)
                        .frame(width: 1, height: 17)
                        .padding(.horizontal, 2)

                    CNIconButton(
                        symbol: "rectangle.split.2x1",
                        size: 12,
                        active: showRail,
                        help: "Page Thumbnails"
                    ) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            showRail.toggle()
                        }
                    }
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

    private func scaledPage(scale: CGFloat) -> some View {
        ZStack {
            pageContent
                .frame(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height)
                .scaleEffect(scale, anchor: .center)
        }
        .frame(
            width: CNMetrics.pageLogicalSize.width * scale,
            height: logicalSize.height * scale
        )
        .shadow(color: Color.black.opacity(0.17), radius: 20, x: 0, y: 10)
        .overlay(
            Rectangle()
                .stroke(Color.black.opacity(0.08), lineWidth: 0.8)
        )
    }

    private var pageContent: some View {
        ZStack(alignment: .topLeading) {
            Color.white

            if let pageImage {
                Image(uiImage: pageImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height)
                    .clipped()
            } else if isLoadingPage {
                ProgressView()
                    .tint(CNColor.accent)
                    .frame(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height)
            }

            DrawingCanvasView(
                noteID: note.id,
                drawingKey: "pdf-\(currentIndex)",
                pageSize: CGSize(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height),
                tools: tools,
                controller: canvasController,
                drawings: app.drawings,
                pencilOnly: app.pencilOnly,
                isDrawingEnabled: pdfTool != .text,
                onChange: drawingDidSave
            )
            .frame(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height)
            .id("pdf-\(currentIndex)")

            if pdfTool == .text {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                let width = max(1, CNMetrics.pageLogicalSize.width)
                                let height = max(1, logicalSize.height)
                                pendingTextPoint = CGPoint(
                                    x: min(max(value.location.x / width, 0.03), 0.62),
                                    y: min(max(value.location.y / height, 0.03), 0.90)
                                )
                                textDraft = ""
                                showTextPrompt = true
                            }
                    )
            }

            ForEach(currentTextAnnotations) { annotation in
                let available = max(
                    48,
                    CNMetrics.pageLogicalSize.width * 0.94 - annotation.unitX * CNMetrics.pageLogicalSize.width
                )
                let textWidth = min(CNMetrics.pageLogicalSize.width * 0.56, available)

                Text(annotation.text)
                    .font(.system(
                        size: CNMetrics.pageLogicalSize.width * 0.0245,
                        weight: .medium,
                        design: .default
                    ))
                    .foregroundStyle(CNColor.paperInk)
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: textWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(
                        x: annotation.unitX * CNMetrics.pageLogicalSize.width,
                        y: annotation.unitY * logicalSize.height
                    )
                    .allowsHitTesting(pdfTool == .text)
                    .onTapGesture {}
                    .contextMenu {
                        Button(role: .destructive) {
                            deleteText(annotation)
                        } label: {
                            Label("Delete Text", systemImage: "trash")
                        }
                    }
            }

            if isLoadingPage && pageImage != nil {
                ProgressView()
                    .controlSize(.small)
                    .tint(CNColor.accent)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(CNColor.surface)
                    )
                    .padding(12)
            }
        }
        .frame(width: CNMetrics.pageLogicalSize.width, height: logicalSize.height)
        .clipped()
    }

    private func pageScale(for size: CGSize) -> CGFloat {
        let horizontal = (size.width - 84) / CNMetrics.pageLogicalSize.width
        let vertical = (size.height - 20) / max(1, logicalSize.height)
        return max(0.18, min(horizontal, vertical, 1.1))
    }

    private func bootstrap() {
        tools.tool = .pen
        textAnnotations = app.pdf.textAnnotations(noteID: note.id)

        let actualCount = app.pdf.pageCount(noteID: note.id)
        pageCount = actualCount
        if pageCount > 0 {
            currentIndex = min(max(0, currentIndex), pageCount - 1)
            logicalSize = app.pdf.logicalPageSize(noteID: note.id, index: currentIndex)
        }
        if note.pdfPageCount != pageCount {
            note.pdfPageCount = pageCount
            app.saveContext()
        }
    }

    private func loadPage() async {
        guard pageCount > 0, currentIndex < pageCount else {
            pageImage = nil
            isLoadingPage = false
            return
        }
        logicalSize = app.pdf.logicalPageSize(noteID: note.id, index: currentIndex)
        isLoadingPage = true
        pageImage = nil

        let service = app.pdf
        let noteID = note.id
        let index = currentIndex
        let image = await Task.detached(priority: .userInitiated) {
            service.renderPageImage(
                noteID: noteID,
                index: index,
                scale: 2,
                includeOverlays: false
            )
        }.value

        guard !Task.isCancelled else { return }
        pageImage = image
        isLoadingPage = false
    }

    private func selectPage(_ index: Int) {
        guard index >= 0, index < pageCount else { return }
        CNHaptics.selection()
        withAnimation(.easeOut(duration: 0.14)) {
            currentIndex = index
        }
        logicalSize = app.pdf.logicalPageSize(noteID: note.id, index: index)
    }

    private func addText() {
        defer {
            pendingTextPoint = nil
            textDraft = ""
        }
        let trimmed = textDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let point = pendingTextPoint, !trimmed.isEmpty else { return }

        do {
            _ = try app.pdf.addTextAnnotation(
                noteID: note.id,
                pageIndex: currentIndex,
                text: trimmed,
                unitX: Double(point.x),
                unitY: Double(point.y)
            )
            textAnnotations = app.pdf.textAnnotations(noteID: note.id)
            note.updatedAt = Date()
            app.saveContext()
            CNHaptics.success()
        } catch {
            app.present(error, title: "Could not add text")
        }
    }

    private func deleteText(_ annotation: PDFTextAnnotation) {
        do {
            try app.pdf.removeTextAnnotation(noteID: note.id, annotationID: annotation.id)
            textAnnotations = app.pdf.textAnnotations(noteID: note.id)
            note.updatedAt = Date()
            app.saveContext()
        } catch {
            app.present(error, title: "Could not delete text")
        }
    }

    private func drawingDidSave() {
        note.updatedAt = Date()
        app.saveContext()
    }

    private func exportCurrentPage() {
        canvasController.flushSynchronously()
        app.export(note, format: .png, pageIndex: currentIndex)
    }
}
