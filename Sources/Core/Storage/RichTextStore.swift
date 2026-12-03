import Foundation
import PencilKit
import UIKit

/// Rich text bodies are archived `NSAttributedString` documents. Attachments
/// (images) travel inside the archive. SwiftData keeps only searchable plain
/// text and metadata, keeping the database light.
final class RichTextStore {
    private let storage: StorageManager
    private let queue = DispatchQueue(label: "com.codenote.richtext", qos: .utility)

    init(storage: StorageManager) {
        self.storage = storage
    }

    func hasDocument(noteID: UUID) -> Bool {
        FileManager.default.fileExists(atPath: storage.textURL(noteID).path)
    }

    func load(noteID: UUID) -> NSAttributedString? {
        let url = storage.textURL(noteID)
        guard let data = try? Data(contentsOf: url) else { return nil }

        if let attributed = try? NSKeyedUnarchiver.unarchivedObject(
            ofClass: NSAttributedString.self,
            from: data
        ) {
            return attributed
        }

        if let any = try? NSKeyedUnarchiver.unarchivedObject(
            ofClasses: [NSAttributedString.self, NSMutableAttributedString.self],
            from: data
        ), let object = any as? NSAttributedString {
            return object
        }

        return nil
    }

    func save(_ attributed: NSAttributedString, noteID: UUID) {
        let snapshot = NSAttributedString(attributedString: attributed)
        let target = storage.textURL(noteID)
        queue.async {
            do {
                try FileManager.default.createDirectory(
                    at: target.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let data = try NSKeyedArchiver.archivedData(
                    withRootObject: snapshot,
                    requiringSecureCoding: true
                )
                try data.write(to: target, options: .atomic)
            } catch {
                // Keep the previous atomic document on failure.
            }
        }
    }

    func saveImmediately(_ attributed: NSAttributedString, noteID: UUID) throws {
        let snapshot = NSAttributedString(attributedString: attributed)
        let target = storage.textURL(noteID)
        try queue.sync {
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try NSKeyedArchiver.archivedData(
                withRootObject: snapshot,
                requiringSecureCoding: true
            )
            try data.write(to: target, options: .atomic)
        }
    }

    func delete(noteID: UUID) {
        try? FileManager.default.removeItem(at: storage.textURL(noteID))
    }

    // MARK: - Default documents

    static func bodyAttributes(
        font: UIFont = CNUIFont.text(17),
        color: UIColor = UIColor(hex: 0x27251F)
    ) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        paragraph.paragraphSpacing = 8
        paragraph.minimumLineHeight = font.pointSize * 1.48
        return [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
    }

    static func welcomeDocument() -> NSAttributedString {
        let ink = UIColor(hex: 0x27251F)
        let secondary = UIColor(hex: 0x746E62)
        let accent = UIColor(hex: 0x3A5C4E)

        let result = NSMutableAttributedString()

        let eyebrow = NSMutableParagraphStyle()
        eyebrow.paragraphSpacing = 8
        result.append(NSAttributedString(
            string: "CODENOTE\n",
            attributes: [
                .font: CNUIFont.text(11, weight: .semibold),
                .foregroundColor: accent,
                .kern: 1.4,
                .paragraphStyle: eyebrow
            ]
        ))

        let lead = NSMutableParagraphStyle()
        lead.lineSpacing = 6
        lead.paragraphSpacing = 18
        lead.minimumLineHeight = 35
        result.append(NSAttributedString(
            string: "Your notes, kept beautifully.\n",
            attributes: [
                .font: CNUIFont.serif(27, weight: .semibold),
                .foregroundColor: ink,
                .paragraphStyle: lead
            ]
        ))

        let body = NSMutableParagraphStyle()
        body.lineSpacing = 5
        body.paragraphSpacing = 12
        body.minimumLineHeight = 26
        result.append(NSAttributedString(
            string: "A quiet place to write, sketch and mark up documents. Everything stays on this iPad — no account, no subscription, no connection required.\n",
            attributes: [
                .font: CNUIFont.text(17),
                .foregroundColor: ink,
                .paragraphStyle: body
            ]
        ))

        result.append(NSAttributedString(
            string: "A few things to try\n",
            attributes: [
                .font: CNUIFont.serif(19, weight: .semibold),
                .foregroundColor: ink,
                .paragraphStyle: body
            ]
        ))

        let bullets = [
            "Create a notebook and write with Apple Pencil.",
            "Import a PDF, then draw or add text above the page.",
            "Tag a note, favourite it, or keep it in a folder.",
            "Export any note as a clean PDF from the ••• menu."
        ]

        for bullet in bullets {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 4
            paragraph.paragraphSpacing = 8
            paragraph.minimumLineHeight = 24
            paragraph.headIndent = 20
            paragraph.firstLineHeadIndent = 0
            result.append(NSAttributedString(
                string: "•\t\(bullet)\n",
                attributes: [
                    .font: CNUIFont.text(16),
                    .foregroundColor: ink,
                    .paragraphStyle: paragraph
                ]
            ))
        }

        result.append(NSAttributedString(
            string: "\nUse Command-N for a new note, Command-Shift-N for a notebook, and Command-F to search.\n",
            attributes: [
                .font: CNUIFont.text(14),
                .foregroundColor: secondary,
                .paragraphStyle: body
            ]
        ))

        result.append(NSAttributedString(
            string: "\nLasting work, not busywork.",
            attributes: [
                .font: CNUIFont.serif(15, weight: .medium),
                .foregroundColor: accent,
                .paragraphStyle: body
            ]
        ))

        return result
    }
}
