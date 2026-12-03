import XCTest
@testable import Codenote

final class PaperGeometryTests: XCTestCase {
    func testEveryTemplateProducesValidMarks() {
        let size = CNMetrics.pageLogicalSize
        for template in PaperTemplate.allCases {
            let marks = PaperGeometry.marks(for: template, size: size)
            if template == .blank {
                XCTAssertTrue(marks.isEmpty, "Blank paper should have no marks")
            } else {
                XCTAssertFalse(marks.isEmpty, "\(template.title) should draw marks")
                for mark in marks {
                    XCTAssertLessThanOrEqual(mark.start.x, size.width + 0.5)
                    XCTAssertLessThanOrEqual(mark.end.y, size.height + 0.5)
                    XCTAssertGreaterThanOrEqual(mark.start.x, -0.5)
                    XCTAssertGreaterThanOrEqual(mark.end.y, -0.5)
                }
            }
        }
    }

    func testMusicTemplateHasSixStaves() {
        let marks = PaperGeometry.marks(for: .music, size: CNMetrics.pageLogicalSize)
        let strongLines = marks.filter { $0.role == .strong && $0.start.y == $0.end.y }
        XCTAssertEqual(strongLines.count, 12, "Six staves × top/bottom line")
    }

    func testZeroSizeIsSafe() {
        XCTAssertTrue(PaperGeometry.marks(for: .grid, size: .zero).isEmpty)
    }
}
