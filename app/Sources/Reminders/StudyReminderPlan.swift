import DesignSystem
import Foundation
import SharedModels

/// One reminder, ready to hand to the system.
public struct StudyReminder: Equatable, Sendable {
    public var id: String
    public var date: Date
    public var title: String
    public var body: String
    /// Opened by a tap.
    public var link: String
    /// Answers to choose from on the notification itself; empty for a kanji card.
    public var options: [String] = []
    public var answer: String = ""
    /// Shown once it is answered: "夢 = dream", then its readings and a word.
    public var solution: String = ""
    public var note: String = ""
    /// The kanji whose picture goes with it. Questions have none: it gives them away.
    public var picture: String?
}

/// Lays out the coming days' reminders from what the learner is studying: a question
/// and a kanji to look at, in turn.
public enum StudyReminderPlan {
    /// iOS keeps the 64 soonest; a few stay free for repeats and answers.
    static let limit = 56
    static let days = 14
    public static let maxPerDay = 4

    public static func make(_ snapshot: StudySnapshot, hours: [Int], from now: Date,
                            calendar: Calendar = .current,
                            using rng: inout some RandomNumberGenerator) -> [StudyReminder] {
        let language = snapshot.appLanguage
        let dates = slots(hours: hours, from: now, calendar: calendar)
        let quizzes = questions(snapshot, language, using: &rng)
        let cards = snapshot.cards.map { card($0) }
        var out: [StudyReminder] = []
        var quiz = 0, look = 0
        for (index, date) in dates.enumerated() {
            var reminder: StudyReminder
            if index.isMultiple(of: 2) && !quizzes.isEmpty || cards.isEmpty {
                guard !quizzes.isEmpty else { break }
                reminder = quizzes[quiz % quizzes.count]; quiz += 1
            } else {
                reminder = cards[look % cards.count]; look += 1
            }
            reminder.date = date
            reminder.id = "study-\(index)"
            out.append(reminder)
        }
        return out
    }

    static func slots(hours: [Int], from now: Date, calendar: Calendar) -> [Date] {
        let hours = Array(Set(hours.filter { (0..<24).contains($0) })).sorted().prefix(maxPerDay)
        let today = calendar.startOfDay(for: now)
        let all = (0..<days).flatMap { day -> [Date] in
            guard let date = calendar.date(byAdding: .day, value: day, to: today) else { return [] }
            return hours.compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: date) }
        }
        return Array(all.filter { $0 > now }.prefix(limit))
    }

    private static func card(_ card: StudyCard) -> StudyReminder {
        StudyReminder(id: "", date: .distantPast, title: "\(card.glyph)  \(card.meaning)", body: note(card),
                      link: card.url?.absoluteString ?? "mykanji://study", picture: card.glyph)
    }

    private static func note(_ card: StudyCard) -> String {
        var lines = [card.readings]
        if let word = card.word {
            let reading = card.wordReading.map { "（\($0)）" } ?? ""
            lines.append("\(word)\(reading) \(card.wordMeaning ?? "")")
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private static var howTo: L10nText { Platform.isMac ? L.reminderHowToMac : L.reminderHowTo }

    /// Meaning questions from the kanji being studied, taking turns with reading
    /// questions from the level's words.
    private static func questions(_ snapshot: StudySnapshot, _ language: AppLanguage,
                                  using rng: inout some RandomNumberGenerator) -> [StudyReminder] {
        var meanings: [StudyReminder] = []
        for card in snapshot.cards {
            let others = Set(snapshot.cards.map(\.meaning)).subtracting([card.meaning]).sorted()
                .shuffled(using: &rng).prefix(3)
            guard others.count >= 2 else { continue }
            meanings.append(StudyReminder(
                id: "", date: .distantPast, title: L.reminderMeaning(card.glyph, language),
                body: howTo[language], link: card.url?.absoluteString ?? "mykanji://study",
                options: ([card.meaning] + others).shuffled(using: &rng), answer: card.meaning,
                solution: "\(card.glyph) = \(card.meaning)", note: note(card)))
        }
        let readings = snapshot.questions.shuffled(using: &rng).prefix(meanings.isEmpty ? 60 : meanings.count).map {
            StudyReminder(
                id: "", date: .distantPast, title: L.reminderReading($0.word, language),
                body: $0.meaning.isEmpty ? howTo[language] : "\($0.meaning)\n\(howTo[language])",
                link: "mykanji://study", options: $0.options, answer: $0.answer,
                solution: "\($0.word)（\($0.answer)）", note: $0.meaning)
        }
        var out: [StudyReminder] = []
        for index in 0..<max(meanings.count, readings.count) {
            if meanings.indices.contains(index) { out.append(meanings[index]) }
            if readings.indices.contains(index) { out.append(readings[index]) }
        }
        return out
    }
}
