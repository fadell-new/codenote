import PDFKit
import PencilKit
import UIKit
import XCTest
@testable import Codenote

final class ServiceIntegrationTests: XCTestCase {
    private var root: URL!
    private var storage: StorageManager!
    private var drawings: DrawingStore!
    private var pdf: PDFService!
    private var exporters: ExportService!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodenoteServiceTests-\(UUID().uuidString)", isDirectory: true)
        storage = StorageManager(root: root)
        try storage.prepare()
        drawings = DrawingStore(storage: storage)
        pdf = PDFService(storage: storage, drawings: drawings)
        exporters = ExportService(
            storage: storage,
            drawings: drawings,
            richText: RichTextStore(storage: storage),
            pdf: pdf
        )
    }

    override func tearDownWithError() throws {
        drawings?.clearMemoryCache()
        if let root {
            try? FileManager.default.removeItem(at: root)
        }
    }

    @MainActor
    func testDrawingPersistsAndRenders() throws {
        let noteID = UUID()
        let pageID = UUID()
        try storage.ensureNoteDirectory(noteID)

        let strokes = ShapeGeometry.strokes(
            kind: .line,
            from: CGPoint(x: 40, y: 40),
            to: CGPoint(x: 300, y: 220),
            color: .black,
            width: 4
        )
        XCTAssertFalse(strokes.isEmpty)
        let drawing = PKDrawing(strokes: strokes)

        drawings.saveNow(drawing, noteID: noteID, key: "page-\(pageID.uuidString)")
        let loaded = drawings.load(noteID: noteID, key: "page-\(pageID.uuidString)")
        XCTAssertEqual(loaded?.strokes.count, strokes.count)

        let image = drawings.renderImage(
            noteID: noteID,
            key: "page-\(pageID.uuidString)",
            pageSize: CNMetrics.pageLogicalSize,
            scale: 1
        )
        XCTAssertNotNil(image)

        drawings.saveNow(PKDrawing(), noteID: noteID, key: "page-\(pageID.uuidString)")
        XCTAssertNil(drawings.load(noteID: noteID, key: "page-\(pageID.uuidString)"))
    }

    @MainActor
    func testPDFRenderAnnotateAndFlatten() throws {
        let noteID = UUID()
        try makePDF(noteID: noteID)

        XCTAssertEqual(pdf.pageCount(noteID: noteID), 1)
        XCTAssertEqual(pdf.pageSize(noteID: noteID, index: 0)?.width ?? 0, 595.28, accuracy: 1)
        XCTAssertEqual(pdf.logicalPageSize(noteID: noteID, index: 0).width, 768, accuracy: 0.5)

        let rendered = pdf.renderPageImage(noteID: noteID, index: 0, scale: 1, includeOverlays: false)
        XCTAssertNotNil(rendered)
        XCTAssertEqual(rendered?.size.width ?? 0, 768, accuracy: 1)

        let annotation = try pdf.addTextAnnotation(
            noteID: noteID,
            pageIndex: 0,
            text: "Test annotation",
            unitX: 0.1,
            unitY: 0.2
        )
        XCTAssertEqual(pdf.textAnnotations(noteID: noteID).count, 1)

        let flattened = root.appendingPathComponent("flattened.pdf")
        try pdf.exportFlattened(noteID: noteID, title: "Test PDF", to: flattened)
        XCTAssertGreaterThan((try? Data(contentsOf: flattened).count) ?? 0, 0)
        XCTAssertEqual(PDFDocument(url: flattened)?.pageCount, 1)

        try pdf.removeTextAnnotation(noteID: noteID, annotationID: annotation.id)
        XCTAssertTrue(pdf.textAnnotations(noteID: noteID).isEmpty)

        try pdf.makePreview(noteID: noteID)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storage.previewURL(noteID).path))
    }

    @MainActor
    func testNotebookExportCreatesCoverAndPage() throws {
        let noteID = UUID()
        let pageID = UUID()
        try storage.ensureNoteDirectory(noteID)

        let strokes = ShapeGeometry.strokes(
            kind: .ellipse,
            from: CGPoint(x: 120, y: 120),
            to: CGPoint(x: 420, y: 320),
            color: .black,
            width: 5
        )
        drawings.saveNow(
            PKDrawing(strokes: strokes),
            noteID: noteID,
            key: "page-\(pageID.uuidString)"
        )

        let url = try exporters.exportPDF(
            noteID: noteID,
            title: "Integration Test",
            kind: .notebook,
            pages: [NotebookPageSnapshot(id: pageID, order: 0, template: .ruled)],
            coverHex: "33544A",
            createdAt: Date(),
            fallbackText: ""
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(PDFDocument(url: url)?.pageCount, 2)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    @MainActor
    func testTextNoteExportsAsPDF() throws {
        let noteID = UUID()
        try storage.ensureNoteDirectory(noteID)
        let body = NSMutableAttributedString(
            string: String(repeating: "Codenote integration text. ", count: 160),
            attributes: RichTextStore.bodyAttributes()
        )
        try RichTextStore(storage: storage).saveImmediately(body, noteID: noteID)

        let url = try exporters.exportPDF(
            noteID: noteID,
            title: "Text Export",
            kind: .text,
            pages: [],
            coverHex: "33544A",
            createdAt: Date(),
            fallbackText: body.string
        )
        XCTAssertGreaterThan(PDFDocument(url: url)?.pageCount ?? 0, 1)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    private func makePDF(noteID: UUID) throws {
        try storage.ensureNoteDirectory(noteID)
        let bounds = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        try renderer.writePDF(to: storage.pdfURL(noteID)) { context in
            context.beginPage()
            ("Codenote PDF test" as NSString).draw(
                at: CGPoint(x: 60, y: 80),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 24),
                    .foregroundColor: UIColor.black
                ]
            )
        }
    }
}
