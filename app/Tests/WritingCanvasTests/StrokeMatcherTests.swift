import CoreGraphics
import XCTest

@testable import WritingCanvas

final class StrokeMatcherTests: XCTestCase {
    /// 三: three level strokes, one above another.
    private let three = ["M20,25 L88,25", "M28,54 L80,54", "M12,88 L96,88"]

    func testAcceptsAShakyCopyOfTheStroke() {
        let drawn = (0...10).map { CGPoint(x: 26 + CGFloat($0) * 6, y: 29 + ($0.isMultiple(of: 2) ? 2 : -2)) }
        XCTAssertEqual(StrokeMatcher.judge(drawn, as: 0, of: three), .right)
    }

    func testTellsWhatIsWrong() {
        let first = StrokeMatcher.points(three[0])
        XCTAssertEqual(StrokeMatcher.judge(first.reversed(), as: 0, of: three), .backwards)
        XCTAssertEqual(StrokeMatcher.judge(StrokeMatcher.points(three[1]), as: 0, of: three), .tooEarly)
        XCTAssertEqual(StrokeMatcher.judge([CGPoint(x: 50, y: 5), CGPoint(x: 50, y: 100)], as: 0, of: three), .wrong)
        XCTAssertEqual(StrokeMatcher.judge([CGPoint(x: 20, y: 25)], as: 0, of: three), .wrong)   // only a tap
        XCTAssertEqual(StrokeMatcher.judge([], as: 0, of: three), .wrong)
    }

    /// The real strokes of every kanji with a picture: each passes as itself, even a
    /// little off, and in its own turn only.
    func testRealKanjiAcceptTheirOwnStrokes() {
        let all = PictureBook.shared.pictures.keys.sorted()
        DispatchQueue.concurrentPerform(iterations: all.count) { at in   // thousands: on every core
            guard let picture = PictureBook.shared.pictures[all[at]] else { return XCTFail(all[at]) }
            for index in picture.strokes.indices {
                let own = StrokeMatcher.points(picture.strokes[index]).map { CGPoint(x: $0.x + 3, y: $0.y - 3) }
                XCTAssertEqual(StrokeMatcher.judge(own, as: index, of: picture.strokes), .right, "\(all[at]) \(index + 1)")
            }
        }
    }
}
