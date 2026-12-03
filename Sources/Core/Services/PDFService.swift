import Foundation
import PDFKit
import UIKit

struct PDFTextAnnotation: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var pageIndex: Int
    var text: String
    var unitX: Double
    var unitY: Double
}

enum PDFServiceError: LocalizedError {
    case unreadablePDF
    case missingPage
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .unreadablePDF: return "This PDF could not be opened."
        case .missingPage: return "That PDF page could not be found."
        case .writeFailed: return "The file could not be written."
        }
    }
}

final class PDFService {
    private let storage: StorageManager
    private let drawings: DrawingStore

    init(storage: StorageManager, drawings: DrawingStore) {
        self.storage = storage
        self.drawings = drawings
    }

    // MARK: - Documents

    func document(noteID: UUID) -> PDFDocument? {
        PDFDocument(url: storage.pdfURL(noteID))
    }

    func pageCount(noteID: UUID) -> Int {
        document(noteID: noteID)?.pageCount ?? 0
    }

    func pageSize(noteID: UUID, index: Int) -> CGSize? {
        guard let document = document(noteID: noteID),
              let page = document.page(at: index) else { return nil }
        return page.bounds(for: .mediaBox).size
    }

    func importPDF(from source: URL, noteID: UUID) throws -> Int {
        try storage.ensureNoteDirectory(noteID)
        let destination = storage.pdfURL(noteID)
        if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: source, to: destination)
        guard let document = PDFDocument(url: destination) else {
            throw PDFServiceError.unreadablePDF
        }
        return document.pageCount
    }

    // MARK: - Rendering

    /// Logical on-screen page width is always 768 points, matching the
    /// notebook page coordinate system. Height follows the PDF page.
    func logicalPageSize(noteID: UUID, index: Int) -> CGSize {
        guard let size = pageSize(noteID: noteID, index: index), size.width > 0 else {
            return CNMetrics.pageLogicalSize
        }
        let height = CNMetrics.pageLogicalSize.width * (size.height / size.width)
        return CGSize(width: CNMetrics.pageLogicalSize.width, height: height.rounded())
    }

    /// Renders a PDF page upright. Overlays are optional so the live editor
    /// can draw annotations itself on top of a clean page.
    func renderPageImage(
        noteID: UUID,
        index: Int,
        scale: CGFloat,
        includeOverlays: Bool
    ) -> UIImage? {
        guard let document = document(noteID: noteID),
              let page = document.page(at: index) else { return nil }

        let pageBounds = page.bounds(for: .mediaBox)
        guard pageBounds.width > 0, pageBounds.height > 0 else { return nil }

        let logical = logicalPageSize(noteID: noteID, index: index)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: logical, format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(origin: .zero, size: logical))

            cg.saveGState()
            cg.translateBy(x: 0, y: logical.height)
            cg.scaleBy(x: logical.width / pageBounds.width, y: -logical.height / pageBounds.height)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()

            if includeOverlays {
                drawOverlays(noteID: noteID, pageIndex: index, in: cg, size: logical)
            }
        }
        return image
    }

    func renderThumbnail(noteID: UUID, index: Int, size: CGSize, scale: CGFloat = 2) -> UIImage? {
        guard let document = document(noteID: noteID),
              let page = document.page(at: index) else { return nil }
        return page.thumbnail(of: size, for: .mediaBox)
    }

    private func drawOverlays(noteID: UUID, pageIndex: Int, in cg: CGContext, size: CGSize) {
        let pageRect = CGRect(origin: .zero, size: size)

        if let drawingImage = drawings.renderImage(
            noteID: noteID,
            key: "pdf-\(pageIndex)",
            pageSize: size,
            scale: 2
        ) {
            drawingImage.draw(in: pageRect)
        }

        let annotations = textAnnotations(noteID: noteID).filter { $0.pageIndex == pageIndex }
        for annotation in annotations {
            drawTextAnnotation(annotation, in: cg, pageSize: size)
        }
    }

    private func drawTextAnnotation(_ annotation: PDFTextAnnotation, in cg: CGContext, pageSize: CGSize) {
        let fontSize = max(9, pageSize.width * 0.0245)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = fontSize * 0.18
        paragraph.lineBreakMode = .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize, weight: .medium),
            .foregroundColor: UIColor(hex: 0x27251F),
            .paragraphStyle: paragraph
        ]

        let originX = CGFloat(annotation.unitX) * pageSize.width
        let maxWidth = max(60, min(pageSize.width * 0.56, pageSize.width * 0.94 - originX))
        let text = annotation.text as NSString
        let bounding = text.boundingRect(
            with: CGSize(width: maxWidth, height: pageSize.height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )

        let originY = CGFloat(annotation.unitY) * pageSize.height
        let rect = CGRect(
            x: min(max(4, originX), pageSize.width - 8),
            y: min(max(4, originY), pageSize.height - 8),
            width: max(24, min(bounding.width + 4, maxWidth)),
            height: max(fontSize * 1.4, bounding.height + 4)
        )
        text.draw(
            with: rect,
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )
    }

    func makePreview(noteID: UUID, pageIndex: Int = 0) throws {
        guard let image = renderPageImage(
            noteID: noteID,
            index: max(0, pageIndex),
            scale: 1.2,
            includeOverlays: true
        ), let data = image.pngData() else {
            throw PDFServiceError.unreadablePDF
        }
        try storage.write(data, to: storage.previewURL(noteID))
    }

    // MARK: - Text annotations (sidecar, crash-safe)

    func textAnnotations(noteID: UUID) -> [PDFTextAnnotation] {
        guard let data = try? Data(contentsOf: storage.pdfTextURL(noteID)),
              let decoded = try? JSONDecoder().decode([PDFTextAnnotation].self, from: data) else {
            return []
        }
        return decoded
    }

    @discardableResult
    func addTextAnnotation(
        noteID: UUID,
        pageIndex: Int,
        text: String,
        unitX: Double,
        unitY: Double
    ) throws -> PDFTextAnnotation {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PDFServiceError.writeFailed }

        var annotations = textAnnotations(noteID: noteID)
        let annotation = PDFTextAnnotation(
            pageIndex: pageIndex,
            text: trimmed,
            unitX: min(max(unitX, 0.03), 0.62),
            unitY: min(max(unitY, 0.03), 0.90)
        )
        annotations.append(annotation)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(annotations)
        try storage.write(data, to: storage.pdfTextURL(noteID))
        return annotation
    }

    func removeTextAnnotation(noteID: UUID, annotationID: UUID) throws {
        var annotations = textAnnotations(noteID: noteID)
        annotations.removeAll { $0.id == annotationID }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(annotations)
        try storage.write(data, to: storage.pdfTextURL(noteID))
    }

    // MARK: - Export

    func exportFlattened(noteID: UUID, title: String, to destination: URL) throws {
        guard let document = document(noteID: noteID), document.pageCount > 0,
              let firstPage = document.page(at: 0) else {
            throw PDFServiceError.unreadablePDF
        }

        let firstBounds = firstPage.bounds(for: .mediaBox)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: "Codenote",
            kCGPDFContextTitle as String: title
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: firstBounds, format: format)
        let annotations = textAnnotations(noteID: noteID)

        try renderer.writePDF(to: destination) { context in
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                guard bounds.width > 0, bounds.height > 0 else { continue }

                context.beginPage(withBounds: bounds, pageInfo: [:])
                let cg = context.cgContext
                let pageSize = bounds.size

                cg.saveGState()
                cg.translateBy(x: 0, y: pageSize.height)
                cg.scaleBy(x: pageSize.width / bounds.width, y: -pageSize.height / bounds.height)
                cg.translateBy(x: -bounds.minX, y: -bounds.minY)
                page.draw(with: .mediaBox, to: cg)
                cg.restoreGState()

                if let drawingImage = drawings.renderImage(
                    noteID: noteID,
                    key: "pdf-\(index)",
                    pageSize: CGSize(width: 768, height: 768 * (pageSize.height / pageSize.width)),
                    scale: 2
                ) {
                    drawingImage.draw(in: CGRect(origin: .zero, size: pageSize))
                }

                for annotation in annotations where annotation.pageIndex == index {
                    drawTextAnnotation(annotation, in: cg, pageSize: pageSize)
                }

                // A quiet footer marks the export without intruding on content.
                let footer = "Codenote  ·  \(index + 1) / \(document.pageCount)" as NSString
                footer.draw(
                    at: CGPoint(x: pageSize.width * 0.5 - 44, y: pageSize.height - 16),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 6.5, weight: .regular),
                        .foregroundColor: UIColor(hex: 0x746E62, alpha: 0.6)
                    ]
                )
            }
        }
    }
}
