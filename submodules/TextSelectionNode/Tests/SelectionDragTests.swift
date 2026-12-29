import XCTest

final class SelectionDragTests: XCTestCase {
    func testCrossAndRegrab() throws {
        let initial = NSRange(4 ..< 8)
        for knob in [SelectionDrag.Knob.left, .right] {
            let drag = SelectionDrag(range: initial, knob: knob)
            let anchor = knob == .left ? 8 : 4
            XCTAssertEqual(drag.range(at: 1), NSRange(1 ..< anchor))
            XCTAssertNil(drag.range(at: anchor))
            XCTAssertEqual(drag.range(at: 12), NSRange(anchor ..< 12))
            let crossed = try XCTUnwrap(drag.range(at: knob == .left ? 10 : 2))
            XCTAssertEqual(SelectionDrag(range: crossed, knob: .left).range(at: 0), NSRange(0 ..< crossed.upperBound))
            XCTAssertEqual(SelectionDrag(range: crossed, knob: .right).range(at: 15), NSRange(crossed.lowerBound ..< 15))
        }
    }

    func testMultilineUTF16Boundaries() {
        let text = "中文👩🏽‍💻\nSwift" as NSString
        let word = text.range(of: "Swift")
        let emoji = text.range(of: "👩🏽‍💻")
        let drag = SelectionDrag(range: word, knob: .left)
        for index in [0, emoji.lowerBound, emoji.upperBound, word.lowerBound] {
            XCTAssertEqual(drag.range(at: index), NSRange(index ..< text.length))
        }
    }
}
