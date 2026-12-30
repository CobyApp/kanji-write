import ComposableArchitecture
import SharedModels
import XCTest

@testable import Practice

final class PracticeWritingCapabilityTests: XCTestCase {
    func testLevelKanjiIncludesOnlyWritingCapableItems() {
        let previousExam = UserDefaults.standard.string(forKey: "examType")
        UserDefaults.standard.set(ExamType.jlpt.rawValue, forKey: "examType")
        defer {
            if let previousExam {
                UserDefaults.standard.set(previousExam, forKey: "examType")
            } else {
                UserDefaults.standard.removeObject(forKey: "examType")
            }
        }

        var state = PracticeFeature.State()
        state.level = "N5"
        state.kanji = [
            Kanji(
                id: 1, literal: "山", strokeCount: 3, grade: 1, jlptLevel: "N5",
                hasVerifiedStrokeOrder: true, onReadings: ["サン"], kunReadings: ["やま"]
            ),
            Kanji(
                id: 2, literal: "川", strokeCount: 3, grade: 1, jlptLevel: "N5",
                hasVerifiedStrokeOrder: false, onReadings: ["セン"], kunReadings: ["かわ"]
            ),
        ]

        XCTAssertEqual(state.levelItems.map(\.answer), ["山"])
    }
}
