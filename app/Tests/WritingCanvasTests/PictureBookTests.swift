import SharedModels
import SwiftUI
import XCTest
@testable import WritingCanvas

final class PictureBookTests: XCTestCase {
    func testEveryPictureIsComplete() {
        let book = PictureBook.shared
        XCTAssertGreaterThanOrEqual(book.pictures.count, 2383)
        for (kanji, picture) in book.pictures {
            XCTAssertFalse(picture.strokes.isEmpty, kanji)
            for language in ["en", "ko", "ja", "zh"] {
                XCTAssertFalse(picture.story[language, default: ""].isEmpty, "\(kanji) \(language)")
            }
            for mark in picture.shapes {
                XCTAssertNotNil(mark.f ?? mark.s, kanji)
                if let d = mark.d {
                    XCTAssertFalse(SVGPath.path(from: SVGPath.parse(d)).isEmpty, "\(kanji): \(d)")
                } else {
                    XCTAssertTrue(picture.strokes.indices.contains(mark.k ?? -1), kanji)
                }
            }
        }
    }

    func testBuiltKanjiUseOnlyDrawnParts() {
        let book = PictureBook.shared
        XCTAssertEqual(book.parts(of: "淋"), ["水", "林"])
        XCTAssertEqual(book.parts(of: "明"), [], "it has its own picture now")
        for (kanji, parts) in book.builds {
            XCTAssertNil(book.pictures[kanji], "\(kanji) has its own picture")
            for part in parts { XCTAssertNotNil(book.pictures[String(part)], "\(kanji): \(part)") }
        }
    }

    func testPictureQuestionsStayWithTheKanjiBeingStudied() {
        var rng = SystemRandomNumberGenerator()
        let book = PictureBook.shared
        let studying = ["環", "境", "際", "率", "織", "職"]
        for question in book.questions(6, .en, studying: studying, using: &rng) {
            XCTAssertTrue(Set(question.options).isSubset(of: studying))
        }
        // Too few to choose from: basic kanji fill up, never rare ones.
        XCTAssertGreaterThan(book.basics.count, 50)
        for question in book.questions(6, .en, studying: ["環"], using: &rng) {
            XCTAssertTrue(Set(question.options).isSubset(of: book.basics + ["環"]))
        }
    }

    func testPictureQuestionsHaveFourChoicesWithTheAnswer() {
        var rng = SystemRandomNumberGenerator()
        let questions = PictureBook.shared.questions(10, .en, using: &rng)
        XCTAssertEqual(Set(questions.map(\.word)).count, 10)
        for question in questions {
            XCTAssertEqual(Set(question.options).count, 4)
            XCTAssertTrue(question.options.contains(question.answer))
            XCTAssertFalse(question.meaning.isEmpty)
        }
    }
}
