import UIKit
import XCTest
@testable import Codenote

final class RichTextArchiveTests: XCTestCase {
    private var root: URL!
    private var store: RichTextStore!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodenoteRichTextTests-\(UUID().uuidString)", isDirectory: true)
        let storage = StorageManager(root: root)
        try storage.prepare()
        store = RichTextStore(storage: storage)
    }

    override func tearDownWithError() throws {
        if let root {
            try? FileManager.default.removeItem(at: root)
        }
    }

    func testFormattedThaiTextRoundTrip() throws {
        let noteID = UUID()
        let text = NSMutableAttributedString(
            string: "สวัสดี Codenote\n",
            attributes: RichTextStore.bodyAttributes()
        )
        text.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: 0, length: 6))
        text.addAttribute(.backgroundColor, value: UIColor(hex: 0xF2D98A), range: NSRange(location: 0, length: 6))

        try store.saveImmediately(text, noteID: noteID)
        let loaded = store.load(noteID: noteID)

        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.string, text.string)
        XCTAssertNotNil(
            loaded?.attribute(.underlineStyle, at: 0, effectiveRange: nil)
        )
    }

    func testSecureArchiveWithTableAndImage() throws {
        let noteID = UUID()
        let table = NSTextTable()
        table.numberOfColumns = 2
        table.collapsesBorders = true

        let cell = NSTextTableBlock(
            table: table,
            startingRow: 0,
            rowSpan: 1,
            startingColumn: 0,
            columnSpan: 1
        )
        cell.setWidth(0.6, type: .absoluteValueType, for: .border)
        cell.setBorderColor(UIColor(hex: 0xDAD3C4))
        let paragraph = NSMutableParagraphStyle()
        paragraph.textBlocks = [cell]

        let document = NSMutableAttributedString(
            string: "Table\n",
            attributes: [
                .font: CNUIFont.text(13),
                .foregroundColor: UIColor(hex: 0x27251F),
                .paragraphStyle: paragraph
            ]
        )

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32))
        let image = renderer.image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
        }
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
        document.append(NSAttributedString(attachment: attachment))

        try store.saveImmediately(document, noteID: noteID)
        let loaded = store.load(noteID: noteID)

        XCTAssertNotNil(loaded, "Rich text with table and image must survive secure archiving")
        XCTAssertEqual(loaded?.string, document.string)
    }
}
