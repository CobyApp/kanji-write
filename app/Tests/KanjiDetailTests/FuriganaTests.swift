import XCTest

@testable import DesignSystem

final class FuriganaTests: XCTestCase {
    private func shown(_ tokens: [Furigana.Token]) -> [String] {
        tokens.map { token in token.reading.map { "\(token.base)[\($0)]" } ?? token.base }
    }

    func testRubyCoversOnlyTheKanji() {
        XCTAssertEqual(shown(Furigana.trimmed("貯め", reading: "ため")), ["貯[た]", "め"])
        XCTAssertEqual(shown(Furigana.trimmed("お金", reading: "おかね")), ["お", "金[かね]"])
        XCTAssertEqual(shown(Furigana.trimmed("食べ物", reading: "たべもの")), ["食べ物[たべもの]"])
        XCTAssertEqual(shown(Furigana.trimmed("です", reading: nil)), ["です"])
    }

    func testKnownWordKeepsItsReadingWhenInflected() {
        XCTAssertEqual(Furigana.knownReading(of: "起き", surface: "起きる", reading: "おきる"), "おき")
        XCTAssertEqual(Furigana.knownReading(of: "温い", surface: "温い", reading: "ぬるい"), "ぬるい")
        XCTAssertNil(Furigana.knownReading(of: "山道", surface: "山", reading: "やま"))
        XCTAssertNil(Furigana.knownReading(of: "来", surface: "来る", reading: "くる"))
    }

    func testHighlightPrefersTheWordOnItsOwn() {
        let tokens = ["大人", "は", "人", "だ"].map { Furigana.Token(base: $0, reading: nil) }
        XCTAssertEqual(Furigana.highlighted(tokens, word: "人"), [2])
        XCTAssertEqual(Furigana.highlighted(tokens, word: "かな"), [])
    }

    func testEverydayWordsReadTheWayTheyAreSaid() {
        func line(_ text: String) -> String { shown(Furigana.tokens(text)).joined() }
        XCTAssertTrue(line("私は学生です。").hasPrefix("私[わたし]は"))
        XCTAssertTrue(line("お父さんは四時に来た。").hasPrefix("お父[とう]さんは四時[よじ]に"))
        XCTAssertTrue(line("何を食べますか。").hasPrefix("何[なに]を"))
        XCTAssertTrue(line("日本の家。").hasPrefix("日本[にほん]の"))
        for text in ["「はい」と、明後日の二十日に言う。", "三日月がきれいだ。", "十二日。"] {
            XCTAssertEqual(Furigana.tokens(text).map(\.base).joined(), text)
        }
        XCTAssertEqual(shown(Furigana.tokens("私", known: ("私", "わたくし"))), ["私[わたくし]"])
    }

    func testPunctuationNeverStartsALine() {
        func token(_ base: String) -> Furigana.Token { .init(base: base, reading: nil) }
        XCTAssertFalse(Furigana.canBreak(before: token("。"), after: token("した")))
        XCTAssertFalse(Furigana.canBreak(before: token("山"), after: token("「")))
        XCTAssertTrue(Furigana.canBreak(before: token("「"), after: token("は")))
    }
}
