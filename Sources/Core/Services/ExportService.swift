import Foundation
import UIKit

struct NotebookPageSnapshot: Sendable {
    let id: UUID
    let order: Int
    let template: PaperTemplate
}

enum ExportError: LocalizedError {
    case unsupported
    case renderFailed
    case missingDocument

    var errorDescription: String? {
        switch self {
        case .unsupported: return "This note cannot be exported in that format."
        case .renderFailed: return "The export could not be rendered."
        case .missingDocument: return "The note's document could not be found."
        }
    }
}

final class ExportService {
    private let storage: StorageManager
    private let drawings: DrawingStore
    private let richText: RichTextStore
    private let pdf: PDFService

    private let pageSize = CGSize(width: 595.28, height: 841.89)

    init(storage: StorageManager, drawings: DrawingStore, richText: RichTextStore, pdf: PDFService) {
        self.storage = storage
        self.drawings = drawings
        self.richText = richText
        self.pdf = pdf
    }

    // MARK: - PDF export

    func exportPDF(
        noteID: UUID,
        title: String,
        kind: NoteKind,
        pages: [NotebookPageSnapshot],
        coverHex: String,
        createdAt: Date,
        fallbackText: String
    ) throws -> URL {
        let directory = try storage.createFreshExportDirectory()
        let destination = directory.appendingPathComponent("\(safeFileName(title)).pdf")

        switch kind {
        case .text:
            try writeTextPDF(
                noteID: noteID,
                title: title,
                createdAt: createdAt,
                fallbackText: fallbackText,
                to: destination
            )
        case .notebook:
            try writeNotebookPDF(
                noteID: noteID,
                title: title,
                pages: pages,
                coverHex: coverHex,
                createdAt: createdAt,
                to: destination
            )
        case .pdf:
            try pdf.exportFlattened(noteID: noteID, title: title, to: destination)
        }

        return destination
    }

    private func writeTextPDF(
        noteID: UUID,
        title: String,
        createdAt: Date,
        fallbackText: String,
        to destination: URL
    ) throws {
        var body = richText.load(noteID: noteID)
        if body == nil || (body?.length ?? 0) == 0 {
            let text = fallbackText.isEmpty ? "This note is empty." : fallbackText
            body = NSAttributedString(
                string: text,
                attributes: RichTextStore.bodyAttributes(
                    font: CNUIFont.text(15),
                    color: UIColor(hex: 0x27251F)
                )
            )
        }

        let attributed = body ?? NSAttributedString(string: fallbackText)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: "Codenote",
            kCGPDFContextTitle as String: title
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)

        let margin: CGFloat = 58
        let contentWidth = pageSize.width - margin * 2
        let ink = UIColor(hex: 0x27251F)
        let secondary = UIColor(hex: 0x746E62)
        let accent = UIColor(hex: 0x3A5C4E)

        var location = 0
        var pageIndex = 0

        try renderer.writePDF(to: destination) { context in
            repeat {
                context.beginPage()
                let cg = context.cgContext
                UIColor(hex: 0xFBF8F0).setFill()
                cg.fill(CGRect(origin: .zero, size: pageSize))

                var bodyTop: CGFloat = 0

                if pageIndex == 0 {
                    let eyebrow = "CODENOTE   ·   \(createdAt.formatted(date: .abbreviated, time: .omitted).uppercased())" as NSString
                    eyebrow.draw(
                        at: CGPoint(x: margin, y: 58),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 8, weight: .semibold),
                            .foregroundColor: accent,
                            .kern: 1.2
                        ]
                    )

                    let titleAttributes: [NSAttributedString.Key: Any] = [
                        .font: CNUIFont.serif(28, weight: .semibold),
                        .foregroundColor: ink
                    ]
                    let titleRect = (title as NSString).boundingRect(
                        with: CGSize(width: contentWidth, height: 130),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: titleAttributes,
                        context: nil
                    )
                    (title as NSString).draw(
                        with: CGRect(x: margin, y: 82, width: contentWidth, height: titleRect.height + 4),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: titleAttributes,
                        context: nil
                    )

                    let ruleY = 82 + titleRect.height + 24
                    cg.setStrokeColor(accent.withAlphaComponent(0.55).cgColor)
                    cg.setLineWidth(1)
                    cg.move(to: CGPoint(x: margin, y: ruleY))
                    cg.addLine(to: CGPoint(x: margin + 46, y: ruleY))
                    cg.strokePath()
                    bodyTop = ruleY + 26
                } else {
                    (title as NSString).draw(
                        at: CGPoint(x: margin, y: 44),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 9, weight: .medium),
                            .foregroundColor: secondary
                        ]
                    )
                    cg.setStrokeColor(UIColor(hex: 0xE2DACA).cgColor)
                    cg.setLineWidth(0.6)
                    cg.move(to: CGPoint(x: margin, y: 64))
                    cg.addLine(to: CGPoint(x: pageSize.width - margin, y: 64))
                    cg.strokePath()
                    bodyTop = 88
                }

                let footerHeight: CGFloat = 34
                let available = pageSize.height - bodyTop - footerHeight
                if location < attributed.length {
                    let fit = fittingLength(
                        in: attributed,
                        location: location,
                        width: contentWidth,
                        height: available
                    )
                    let drawLength = max(1, fit)
                    let range = NSRange(location: location, length: min(drawLength, attributed.length - location))
                    attributed.attributedSubstring(from: range).draw(
                        with: CGRect(x: margin, y: bodyTop, width: contentWidth, height: available),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        context: nil
                    )
                    location += range.length
                } else {
                    "This note is empty.".draw(
                        at: CGPoint(x: margin, y: bodyTop + 4),
                        withAttributes: [
                            .font: CNUIFont.serif(14),
                            .foregroundColor: secondary
                        ]
                    )
                }

                let footer = "Codenote   ·   \(pageIndex + 1)" as NSString
                footer.draw(
                    at: CGPoint(x: margin, y: pageSize.height - 26),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 7.5, weight: .regular),
                        .foregroundColor: secondary.withAlphaComponent(0.7),
                        .kern: 0.5
                    ]
                )

                pageIndex += 1
            } while location < attributed.length
        }
    }

    private func writeNotebookPDF(
        noteID: UUID,
        title: String,
        pages: [NotebookPageSnapshot],
        coverHex: String,
        createdAt: Date,
        to destination: URL
    ) throws {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: "Codenote",
            kCGPDFContextTitle as String: title
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)
        let sortedPages = pages.sorted { $0.order < $1.order }

        try renderer.writePDF(to: destination) { context in
            // Cover
            context.beginPage()
            let cg = context.cgContext
            let cover = UIColor(hexString: coverHex, fallback: UIColor(hex: 0x33544A))
            cover.setFill()
            cg.fill(CGRect(origin: .zero, size: pageSize))

            let label = contrastLabel(for: coverHex)
            label.withAlphaComponent(0.10).setFill()
            cg.fill(CGRect(x: 0, y: 0, width: 18, height: pageSize.height))

            cg.setStrokeColor(label.withAlphaComponent(0.28).cgColor)
            cg.setLineWidth(0.8)
            cg.stroke(CGRect(x: 28, y: 28, width: pageSize.width - 56, height: pageSize.height - 56))

            let eyebrow = "CODENOTE" as NSString
            eyebrow.draw(
                at: CGPoint(x: 64, y: 66),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8, weight: .semibold),
                    .foregroundColor: label.withAlphaComponent(0.72),
                    .kern: 2.2
                ]
            )

            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: CNUIFont.serif(34, weight: .semibold),
                .foregroundColor: label.withAlphaComponent(0.96)
            ]
            let titleRect = (title as NSString).boundingRect(
                with: CGSize(width: pageSize.width - 128, height: 220),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: titleAttributes,
                context: nil
            )
            (title as NSString).draw(
                with: CGRect(x: 64, y: pageSize.height * 0.34, width: pageSize.width - 128, height: titleRect.height + 8),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: titleAttributes,
                context: nil
            )

            let metaY = pageSize.height * 0.34 + titleRect.height + 22
            "NOTEBOOK   ·   \(sortedPages.count) \(sortedPages.count == 1 ? "PAGE" : "PAGES")".draw(
                at: CGPoint(x: 64, y: metaY),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: label.withAlphaComponent(0.68),
                    .kern: 1.1
                ]
            )

            "Created \(createdAt.formatted(date: .abbreviated, time: .omitted))".draw(
                at: CGPoint(x: 64, y: pageSize.height - 82),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .regular),
                    .foregroundColor: label.withAlphaComponent(0.55)
                ]
            )

            // Bookmark
            label.withAlphaComponent(0.85).setFill()
            cg.fill(CGRect(x: pageSize.width - 82, y: 0, width: 14, height: 88))

            // Pages
            for (index, page) in sortedPages.enumerated() {
                context.beginPage()
                let pageCG = context.cgContext
                PaperUIKitRenderer.draw(template: page.template, in: pageCG, size: pageSize)

                if let drawing = drawings.renderImage(
                    noteID: noteID,
                    key: "page-\(page.id.uuidString)",
                    pageSize: CNMetrics.pageLogicalSize,
                    scale: 2
                ) {
                    drawing.draw(in: CGRect(origin: .zero, size: pageSize))
                }

                let footer = "\(index + 1) / \(sortedPages.count)" as NSString
                footer.draw(
                    at: CGPoint(x: pageSize.width * 0.5 - 10, y: pageSize.height - 22),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 7, weight: .regular),
                        .foregroundColor: UIColor(hex: 0x746E62, alpha: 0.55)
                    ]
                )
            }
        }
    }

    // MARK: - PNG export

    func exportPNG(
        noteID: UUID,
        title: String,
        kind: NoteKind,
        pageIndex: Int,
        notebookPage: NotebookPageSnapshot?
    ) throws -> URL {
        let directory = try storage.createFreshExportDirectory()
        let suffix = pageIndex > 0 ? "-p\(pageIndex + 1)" : ""
        let destination = directory.appendingPathComponent("\(safeFileName(title))\(suffix).png")

        switch kind {
        case .notebook:
            guard let page = notebookPage else { throw ExportError.unsupported }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: CNMetrics.pageLogicalSize, format: format)
            let image = renderer.image { context in
                PaperUIKitRenderer.draw(
                    template: page.template,
                    in: context.cgContext,
                    size: CNMetrics.pageLogicalSize
                )
                if let drawing = drawings.renderImage(
                    noteID: noteID,
                    key: "page-\(page.id.uuidString)",
                    pageSize: CNMetrics.pageLogicalSize,
                    scale: 2
                ) {
                    drawing.draw(in: CGRect(origin: .zero, size: CNMetrics.pageLogicalSize))
                }
            }
            guard let data = image.pngData() else { throw ExportError.renderFailed }
            try storage.write(data, to: destination)

        case .pdf:
            guard let image = pdf.renderPageImage(
                noteID: noteID,
                index: pageIndex,
                scale: 2,
                includeOverlays: true
            ), let data = image.pngData() else {
                throw ExportError.renderFailed
            }
            try storage.write(data, to: destination)

        case .text:
            throw ExportError.unsupported
        }

        return destination
    }

    // MARK: - Helpers

    private func fittingLength(
        in attributed: NSAttributedString,
        location: Int,
        width: CGFloat,
        height: CGFloat
    ) -> Int {
        let remaining = attributed.length - location
        guard remaining > 0 else { return 0 }

        var low = 0
        var high = remaining
        while low < high {
            let middle = (low + high + 1) / 2
            let range = NSRange(location: location, length: middle)
            let slice = attributed.attributedSubstring(from: range)
            let bounds = slice.boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
            if bounds.height <= height {
                low = middle
            } else {
                high = middle - 1
            }
        }

        guard low > 0 else { return 0 }
        guard low < remaining else { return remaining }

        // Prefer a whitespace boundary so words are not cut in half.
        let string = attributed.string as NSString
        var cut = low
        let floor = max(1, low - 48)
        while cut > floor {
            let character = string.character(at: location + cut - 1)
            if character == 10 || character == 32 {
                break
            }
            cut -= 1
        }
        return max(1, cut)
    }

    private func safeFileName(_ title: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = title
            .components(separatedBy: invalid)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return "Codenote Export" }
        return String(cleaned.prefix(80))
    }

    private func contrastLabel(for hex: String) -> UIColor {
        guard let value = UInt32(hex.replacingOccurrences(of: "#", with: ""), radix: 16) else {
            return UIColor(hex: 0xFBF8F0)
        }
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        let luminance = 0.299 * red + 0.587 * green + 0.114 * blue
        return luminance > 0.62 ? UIColor(hex: 0x24221D) : UIColor(hex: 0xFBF8F0)
    }
}
