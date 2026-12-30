import SharedModels
import XCTest

@testable import DictionaryClient

final class DictionaryClientTests: XCTestCase {
    func testMembershipTablePreservesMissingMembershipAsEmpty() {
        XCTAssertEqual(
            DictionaryClient.resolvedKankenMemberships(
                kanjiID: 1,
                kankenLevel: "準1級",
                membershipsByID: [:],
                membershipTableExists: true
            ),
            []
        )
    }

    func testLegacyDatabaseFallsBackToIntroductionLevel() {
        XCTAssertEqual(
            DictionaryClient.resolvedKankenMemberships(
                kanjiID: 1,
                kankenLevel: "準1級",
                membershipsByID: [:],
                membershipTableExists: false
            ),
            ["準1級"]
        )
    }

    func testLevelPredicatesUseMembershipForKankenAndEqualityForJLPT() {
        XCTAssertEqual(DictionaryClient.kanjiLevelPredicate("N5"), "k.jlpt_level = ?")

        let kankenPredicate = DictionaryClient.kanjiLevelPredicate("準1級")
        XCTAssertTrue(kankenPredicate.contains("FROM kanken_membership km"))
        XCTAssertTrue(kankenPredicate.contains("km.level_label = ?"))
        XCTAssertFalse(kankenPredicate.contains("k.kanken_level"))
    }

    func testLiveReadsBundledKanji() async throws {
        let client = DictionaryClient.liveValue
        let kanji = try await client.allKanji()

        XCTAssertGreaterThan(kanji.count, 2136)

        let yama = try XCTUnwrap(kanji.first { $0.literal == "山" })
        XCTAssertEqual(yama.strokeCount, 3)
        XCTAssertEqual(yama.jlptLevel, "N5")
        XCTAssertTrue(yama.hasVerifiedStrokeOrder)
        XCTAssertTrue(yama.onReadings.contains("サン"))
        XCTAssertTrue(yama.kunReadings.contains("やま"))
        // Radical plumbing: DB radical index → KANGXI glyph.
        XCTAssertEqual(yama.radical, 46)
        XCTAssertEqual(yama.radicalGlyph, "山")
    }

    func testLiveLoadsKankenMemberships() async throws {
        let kanji = try await DictionaryClient.liveValue.allKanji()
        let legacyCounts = [
            "10級": 80, "9級": 160, "8級": 200, "7級": 202, "6級": 193,
            "5級": 191, "4級": 313, "3級": 284, "準2級": 328, "2級": 185,
        ]

        for (level, expectedCount) in legacyCounts {
            XCTAssertEqual(
                kanji.filter { $0.belongs(to: ExamLevel(rawValue: level)!) }.count,
                expectedCount,
                level
            )
        }

        let pre1IDs = Set(
            kanji.filter { $0.belongs(to: .kPre1) }.map(\.id)
        )
        let level1IDs = Set(
            kanji.filter { $0.belongs(to: .k1) }.map(\.id)
        )
        XCTAssertFalse(pre1IDs.isEmpty)
        XCTAssertFalse(level1IDs.isEmpty)
        // Every 級 lists the kanji introduced at it and nothing carried over, so
        // the two advanced levels are disjoint — 1級 used to also carry the 397
        // kanji the source marks "1/準1級", which made it the only cumulative
        // level in the app.
        XCTAssertTrue(pre1IDs.intersection(level1IDs).isEmpty)
    }

    func testLiveLoadsWritingCapabilityIndependentlyOfStrokeCount() async throws {
        let kanji = try await DictionaryClient.liveValue.allKanji()
        let advanced = kanji.filter {
            $0.belongs(to: .kPre1)
                || $0.belongs(to: .k1)
        }

        XCTAssertTrue(advanced.contains { !$0.hasVerifiedStrokeOrder && $0.strokeCount > 0 })
    }

    func testLiveAdvancedKankenItemQueriesStayWithinMembershipScope() async throws {
        let client = DictionaryClient.liveValue
        let kanji = try await client.allKanji()

        for level in ["準1級", "1級"] {
            let memberIDs = Set(
                kanji.filter { $0.belongs(to: ExamLevel(rawValue: level)!) }.map(\.id)
            )
            let radicals = try await client.examRadicalItems(level, 10_000)
            let strokes = try await client.examStrokeItems(level, 10_000)
            let onKun = try await client.examOnKun(level, 10_000)
            let words = try await client.quizWords(level, 20)
            let okurigana = try await client.examOkurigana(level, 20)

            XCTAssertFalse(radicals.isEmpty, level)
            XCTAssertFalse(strokes.isEmpty, level)
            XCTAssertFalse(onKun.isEmpty, level)
            XCTAssertTrue(radicals.allSatisfy { memberIDs.contains($0.kanjiID) }, level)
            XCTAssertTrue(strokes.allSatisfy { memberIDs.contains($0.kanjiID) }, level)
            XCTAssertTrue(onKun.allSatisfy { memberIDs.contains($0.kanjiID) }, level)
            try await assertWords(words, containAnyKanjiIn: memberIDs, client: client, level: level)
            try await assertWords(okurigana, containAnyKanjiIn: memberIDs, client: client, level: level)

            // Both advanced scopes are backed by the generated bank now.
            for kind in ["reading", "orthography"] {
                let questions = try await client.examQuestions(level, kind, 10_000)
                XCTAssertFalse(questions.isEmpty, "\(level) \(kind)")
                XCTAssertTrue(questions.allSatisfy { memberIDs.contains($0.kanjiID) },
                              "\(level) \(kind)")
            }
        }
    }

    func testLiveJLPTItemQueriesStayWithinExactLevelScope() async throws {
        let client = DictionaryClient.liveValue
        let kanji = try await client.allKanji()
        let level = "N5"
        let memberIDs = Set(kanji.filter { $0.jlptLevel == level }.map(\.id))
        let radicals = try await client.examRadicalItems(level, 10_000)
        let strokes = try await client.examStrokeItems(level, 10_000)
        let onKun = try await client.examOnKun(level, 10_000)
        let questions = try await client.examQuestions(level, "reading", 10_000)

        XCTAssertFalse(radicals.isEmpty)
        XCTAssertFalse(strokes.isEmpty)
        XCTAssertFalse(onKun.isEmpty)
        XCTAssertFalse(questions.isEmpty)
        XCTAssertTrue(radicals.allSatisfy { memberIDs.contains($0.kanjiID) })
        XCTAssertTrue(strokes.allSatisfy { memberIDs.contains($0.kanjiID) })
        XCTAssertTrue(onKun.allSatisfy { memberIDs.contains($0.kanjiID) })
        XCTAssertTrue(questions.allSatisfy { memberIDs.contains($0.kanjiID) })
        // Words at a JLPT level come from the tagged vocabulary list, not the
        // 漢検 quizWords query (which scopes by kanji 級 membership and returns
        // nothing for an N-level). jlptVocabulary is scoped by word.jlpt_level
        // in SQL, so the contract here is simply that the level has vocabulary;
        // WordEntry carries no level to re-check kanji membership against.
        let jlptWords = try await client.jlptVocabulary(level, 20)
        XCTAssertFalse(jlptWords.isEmpty)
        try await assertWords(
            try await client.examOkurigana(level, 20),
            containAnyKanjiIn: memberIDs,
            client: client,
            level: level
        )
    }

    func testLiveReadsJLPTQuestionsForKanji() async throws {
        let client = DictionaryClient.liveValue
        let all = try await client.allKanji()
        let yama = try XCTUnwrap(all.first { $0.literal == "山" })

        // The offline JLPT question bank covers every N5–N1 kanji; each question
        // has 4 options and an in-range answer index.
        let questions = try await client.jlptQuestions([yama.id], 2)
        XCTAssertFalse(questions.isEmpty)
        XCTAssertLessThanOrEqual(questions.count, 2)      // per-kanji cap honored
        for q in questions {
            XCTAssertEqual(q.kanjiID, yama.id)
            XCTAssertEqual(q.options.count, 4)
            XCTAssertTrue(q.options.indices.contains(q.answer))
            XCTAssertFalse(q.prompt.isEmpty)
        }
    }

    func testLiveReadsStrokeOrderForKanji() async throws {
        let client = DictionaryClient.liveValue
        let all = try await client.allKanji()
        let yama = try XCTUnwrap(all.first { $0.literal == "山" })

        // Real KanjiVG geometry varies, so assert structure, not exact paths:
        // 山 has 3 strokes and every stroke is a non-empty SVG path starting at M.
        let strokes = try await client.strokeOrder(yama.id)
        XCTAssertEqual(strokes.count, 3)
        XCTAssertTrue(strokes.allSatisfy { $0.hasPrefix("M") })
    }

    func testLiveReadsGlossesForKanji() async throws {
        let client = DictionaryClient.liveValue
        let allKanji = try await client.allKanji()
        let yama = try XCTUnwrap(allKanji.first { $0.literal == "山" })
        let glosses = try await client.glosses(yama.id)
        XCTAssertEqual(glosses["ko"], "메 산")
        XCTAssertNotNil(glosses["en"])
        XCTAssertNotNil(glosses["ja"])
        XCTAssertNotNil(glosses["zh"])
    }

    func testLiveReadsWordsAndSentencesForKanji() async throws {
        let client = DictionaryClient.liveValue
        let allKanji = try await client.allKanji()
        let yama = try XCTUnwrap(allKanji.first { $0.literal == "山" })

        let words = try await client.words(yama.id, 12)
        XCTAssertFalse(words.isEmpty)
        XCTAssertTrue(words.allSatisfy { !$0.surface.isEmpty && !$0.reading.isEmpty })
        // The bundled DB now carries both English and Korean word glosses.
        XCTAssertTrue(words.contains { $0.meaningEn != nil })
        XCTAssertTrue(words.contains { $0.meaningKo != nil })
        // The bundled DB now also carries ja/zh word glosses (4-language parity).
        XCTAssertTrue(words.contains { $0.meaningJa != nil })
        XCTAssertTrue(words.contains { $0.meaningZh != nil })

        let sentences = try await client.sentences(yama.id, 3)
        XCTAssertFalse(sentences.isEmpty)
        XCTAssertTrue(sentences[0].textJa.contains("山"))
        XCTAssertFalse(sentences[0].translations.isEmpty)
    }

    func testLiveReadsWordDetailAndBackLinks() async throws {
        let client = DictionaryClient.liveValue
        let allKanji = try await client.allKanji()
        let yama = try XCTUnwrap(allKanji.first { $0.literal == "山" })

        // Pick a real multi-kanji word containing 山 from the bundled DB.
        let words = try await client.words(yama.id, 50)
        let multi = try XCTUnwrap(words.first { $0.surface.count >= 2 })

        // word(id) round-trips surface/reading + at least one native meaning.
        let fetchedWord = try await client.word(multi.id)
        let fetched = try XCTUnwrap(fetchedWord)
        XCTAssertEqual(fetched.surface, multi.surface)
        XCTAssertFalse(fetched.reading.isEmpty)
        XCTAssertNotNil(fetched.meaningKo ?? fetched.meaningEn)

        // kanjiForWord returns the word's jōyō kanji, ordered by surface position.
        let kanji = try await client.kanjiForWord(multi.id)
        XCTAssertFalse(kanji.isEmpty)
        XCTAssertTrue(kanji.allSatisfy { multi.surface.contains($0.literal) })
        let positions = kanji.map { multi.surface.distance(
            from: multi.surface.startIndex,
            to: multi.surface.firstIndex(of: Character($0.literal))!) }
        XCTAssertEqual(positions, positions.sorted())

        // sentencesForWord: every returned sentence contains the surface.
        let sentences = try await client.sentencesForWord(multi.id, 3)
        XCTAssertTrue(sentences.allSatisfy { $0.textJa.contains(multi.surface) })
    }

    func testLiveReadsRelationsForKanji() async throws {
        let client = DictionaryClient.liveValue
        let allKanji = try await client.allKanji()
        // 大 (big) is common and has antonyms (e.g. 小さい) in JMdict.
        let dai = try XCTUnwrap(allKanji.first { $0.literal == "大" })
        let relations = try await client.relations(dai.id, 20)
        XCTAssertFalse(relations.isEmpty)
        XCTAssertTrue(relations.allSatisfy { $0.type == "antonym" || $0.type == "related" })
        XCTAssertTrue(relations.allSatisfy { !$0.surface.isEmpty })
    }

    private func assertWords(
        _ words: [WordEntry],
        containAnyKanjiIn memberIDs: Set<Int>,
        client: DictionaryClient,
        level: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        XCTAssertFalse(words.isEmpty, level, file: file, line: line)
        for word in words {
            let wordKanjiIDs = Set(try await client.kanjiForWord(word.id).map(\.id))
            XCTAssertFalse(
                wordKanjiIDs.isDisjoint(with: memberIDs),
                "\(level): \(word.surface)",
                file: file,
                line: line
            )
        }
    }

    // MARK: Content a learner relies on

    func testEveryJLPTWordHasATranslatedExample() async throws {
        let client = DictionaryClient.liveValue
        for level in ["N5", "N4", "N3", "N2", "N1"] {
            let words = try await client.jlptVocabulary(level, 3000)
            XCTAssertFalse(words.isEmpty, level)
            for word in words.shuffled().prefix(40) {
                let examples = try await client.sentencesForWord(word.id, 1)
                let first = try XCTUnwrap(examples.first, "\(level) \(word.surface)")
                for language in ["ko", "zh", "en"] {
                    XCTAssertFalse((first.translations[language] ?? "").isEmpty,
                                   "\(word.surface) \(language)")
                }
                XCTAssertFalse([word.meaningKo, word.meaningJa, word.meaningZh, word.meaningEn]
                    .contains { ($0 ?? "").isEmpty }, word.surface)
            }
        }
    }

    func testKanjiPageListsUsefulWordsEachWithAnExample() async throws {
        let client = DictionaryClient.liveValue
        let everyday = try await client.allKanji().filter { $0.jlptLevel != nil }
        for kanji in everyday.shuffled().prefix(150) {
            let words = try await client.words(kanji.id, 12)
            XCTAssertLessThanOrEqual(words.count, 8, kanji.literal)
            for word in words {
                XCTAssertTrue(word.surface.contains(kanji.literal), "\(kanji.literal) \(word.surface)")
                XCTAssertFalse([word.meaningKo, word.meaningJa, word.meaningZh, word.meaningEn]
                    .contains { ($0 ?? "").isEmpty }, word.surface)
                let examples = try await client.sentencesForWord(word.id, 1)
                XCTAssertFalse(examples.isEmpty, word.surface)
            }
            // The first example on the page is about the first word on the page.
            if let first = words.first {
                let own = try await client.sentencesForWord(first.id, 1)
                let shown = try await client.sentences(kanji.id, 1)
                XCTAssertEqual(shown.map(\.id), own.map(\.id), kanji.literal)
            }
        }
        let distance = try XCTUnwrap(everyday.first { $0.literal == "距" })
        let words = try await client.words(distance.id, 12)
        XCTAssertEqual(words.first?.surface, "距離")
        XCTAssertFalse(words.contains { $0.surface == "中距離核戦力" })
    }

    func testAWordSavedBeforeTheDictionaryWasRewrittenStillOpens() async throws {
        // 中距離核戦力 was a word up to 1.7.1 and is no longer listed anywhere.
        let client = DictionaryClient.liveValue
        let listed = try await client.searchWords("中距離核戦力", 5)
        XCTAssertFalse(listed.contains { $0.surface == "中距離核戦力" })
        let found = try await client.word(22349)
        let saved = try XCTUnwrap(found)
        XCTAssertEqual(saved.surface, "中距離核戦力")
        XCTAssertNotNil(saved.meaningKo)
        let kanji = try await client.kanjiForWord(saved.id)
        XCTAssertFalse(kanji.isEmpty)
    }

    func testEveryIdiomHasItsMeaningsAndAnExample() async throws {
        for idiom in try await DictionaryClient.liveValue.allYojijukugo() {
            for language in [AppLanguage.ko, .ja, .zh, .en] {
                XCTAssertFalse((idiom.meaning(language) ?? "").isEmpty, idiom.yoji)
            }
            XCTAssertNotEqual(idiom.meaningZh, idiom.yoji)
            let example = try XCTUnwrap(idiom.example, idiom.yoji)
            XCTAssertTrue(example.textJa.contains(idiom.yoji), idiom.yoji)
            XCTAssertEqual(Set(example.translations.keys), ["ko", "zh", "en"], idiom.yoji)
        }
    }

    func testExamplesNeverComeFromInsideAnotherWord() async throws {
        let client = DictionaryClient.liveValue
        let osu = try await client.searchWords("雄", 20).first { $0.surface == "雄" && $0.reading == "おす" }
        if let osu {
            let examples = try await client.sentencesForWord(osu.id, 5)
            XCTAssertFalse(examples.contains { $0.textJa.contains("英雄") })
        }
    }

    func testJLPTPapersUseOnlyJLPTQuestions() async throws {
        for kind in ["reading", "orthography", "context"] {
            let questions = try await DictionaryClient.liveValue.examQuestions("N3", kind, 500)
            XCTAssertFalse(questions.isEmpty, kind)
            XCTAssertTrue(questions.allSatisfy { $0.level == "N3" }, kind)
        }
    }

    func testBeginnerWordsLeadTheLevelList() async throws {
        let words = try await DictionaryClient.liveValue.quizWords("10級", 200)
        XCTAssertTrue(words.allSatisfy { $0.surface.count <= 7 })
        XCTAssertFalse(words.prefix(20).contains { $0.surface == "見せびらかす" })
    }

    func testSearchPutsTheExactWordFirst() async throws {
        let hits = try await DictionaryClient.liveValue.searchWords("水", 20)
        XCTAssertEqual(hits.first?.surface, "水")
    }

    func testKanjiOpenedFromAWordKeepsItsLevelAndRadical() async throws {
        let client = DictionaryClient.liveValue
        let word = try await client.searchWords("お金", 5).first
        let wordID = try XCTUnwrap(word).id
        let parts = try await client.kanjiForWord(wordID)
        let kanji = try XCTUnwrap(parts.first { $0.literal == "金" })
        XCTAssertEqual(kanji.kankenLevel, "10級")
        XCTAssertNotNil(kanji.radicalGlyph)
    }

    func testEnglishGlossJoinsLeadingSensesWithinARow() {
        XCTAssertEqual(DictionaryClient.shortGloss(["to come near", "to bring near"]),
                       "to come near; to bring near")
        XCTAssertEqual(DictionaryClient.shortGloss([]), "")
        XCTAssertLessThanOrEqual(
            DictionaryClient.shortGloss(["a", String(repeating: "b", count: 60)]).count, 3)
    }

    func testKunReadingsDropDictionaryNotation() {
        let kanji = Kanji(id: 1, literal: "上", strokeCount: 3, grade: nil, jlptLevel: nil,
                          onReadings: [], kunReadings: ["うえ", "-うえ", "うわ-", "あ.げる", "-あ.げる"])
        XCTAssertEqual(kanji.kunReadingsForDisplay, ["うえ", "うわ", "あ(げる)"])
    }
}
