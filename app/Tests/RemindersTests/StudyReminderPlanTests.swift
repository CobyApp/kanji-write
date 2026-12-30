import SharedModels
import XCTest

@testable import Reminders

final class StudyReminderPlanTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }
    private var snapshot: StudySnapshot {
        var snapshot = StudySnapshot.sample(.ko)
        snapshot.questions = [StudyQuestion(word: "火山", meaning: "화산", answer: "かざん", options: ["かざん", "ひやま", "かさん", "ひざん"])]
        return snapshot
    }
    private func plan(_ hours: [Int], _ snapshot: StudySnapshot? = nil) -> [StudyReminder] {
        var rng = SystemRandomNumberGenerator()
        // 2027-01-05 12:30 in Tokyo.
        return StudyReminderPlan.make(snapshot ?? self.snapshot, hours: hours,
                                      from: Date(timeIntervalSince1970: 1_799_119_800), calendar: calendar, using: &rng)
    }

    func testOnlyComingHoursAndNeverMoreThanTheSystemKeeps() {
        let reminders = plan([8, 12, 20])
        let first = calendar.dateComponents([.hour, .minute], from: reminders[0].date)
        XCTAssertEqual(first.hour, 20)
        XCTAssertEqual(first.minute, 0)
        XCTAssertEqual(reminders.map(\.date), reminders.map(\.date).sorted())
        XCTAssertEqual(reminders.count, 40)                       // 14 days of 3, less today's two
        XCTAssertLessThanOrEqual(plan([7, 8, 9, 10, 11]).count, StudyReminderPlan.limit)
        XCTAssertEqual(Set(reminders.map(\.id)).count, reminders.count)
    }

    func testEveryQuestionCanBeAnsweredAndDoesNotShowItsAnswer() {
        let quizzes = plan([20]).filter { !$0.options.isEmpty }
        XCTAssertFalse(quizzes.isEmpty)
        for quiz in quizzes {
            XCTAssertTrue(quiz.options.contains(quiz.answer))
            XCTAssertEqual(Set(quiz.options).count, quiz.options.count)
            XCTAssertNil(quiz.picture)
            XCTAssertFalse(quiz.title.contains(quiz.answer))
        }
        XCTAssertTrue(quizzes.contains { $0.title.contains("火山") })
    }

    func testQuestionsAndKanjiTakeTurns() {
        let mixed = plan([20])
        XCTAssertEqual(mixed.prefix(4).map(\.options.isEmpty), [false, true, false, true])
        XCTAssertTrue(mixed.filter(\.options.isEmpty).allSatisfy { $0.picture != nil })
        // One kanji alone makes no question; it still makes a card.
        var one = snapshot
        one.cards = Array(one.cards.prefix(1))
        one.questions = []
        XCTAssertTrue(plan([20], one).allSatisfy { $0.picture == "山" })
    }

    func testHoursSurviveTheSettingsText() {
        XCTAssertEqual(ReminderSettings.hours("20,8,99,x"), [8, 20])
        XCTAssertEqual(ReminderSettings.text([20, 8]), "8,20")
    }
}
