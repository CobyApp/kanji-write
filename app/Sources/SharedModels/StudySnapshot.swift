import Foundation

/// One kanji as the widget and the Watch show it, already in the app language.
public struct StudyCard: Codable, Equatable, Sendable {
    public var glyph: String
    public var meaning: String
    /// On then kun readings, "ム・ゆめ".
    public var readings: String
    /// A common word written with it.
    public var word: String?
    public var wordReading: String?
    public var wordMeaning: String?

    public init(glyph: String, meaning: String, readings: String,
                word: String? = nil, wordReading: String? = nil, wordMeaning: String? = nil) {
        self.glyph = glyph
        self.meaning = meaning
        self.readings = readings
        self.word = word
        self.wordReading = wordReading
        self.wordMeaning = wordMeaning
    }

    /// Opens this kanji in the app.
    public var url: URL? {
        var link = URLComponents()
        link.scheme = "mykanji"
        link.host = "kanji"
        link.path = "/" + glyph
        return link.url
    }

    /// The kanji a `mykanji://kanji/夢` link names.
    public static func glyph(in url: URL) -> String? {
        guard url.scheme == "mykanji", url.host() == "kanji" else { return nil }
        let name = url.lastPathComponent
        return name.isEmpty || name == "/" ? nil : name
    }
}

/// A reading question for the Watch's quiz.
public struct StudyQuestion: Codable, Equatable, Sendable {
    public var word: String
    public var meaning: String
    public var answer: String
    public var options: [String]

    public init(word: String, meaning: String, answer: String, options: [String]) {
        self.word = word
        self.meaning = meaning
        self.answer = answer
        self.options = options
    }
}

/// What the widget and the Watch app show without the app running: the kanji coming
/// up in the plan and some reading questions at its level. The app writes it; the
/// widget reads it from the App Group, the Watch gets it over WatchConnectivity.
public struct StudySnapshot: Codable, Equatable, Sendable {
    /// "漢検 5級", "JLPT N3".
    public var title: String
    /// The app language (`AppLanguage` raw value).
    public var language: String
    /// Days since 1970 when it was written; the questions change with it.
    public var day: Int
    public var cards: [StudyCard]
    public var questions: [StudyQuestion]

    public init(title: String, language: String, day: Int, cards: [StudyCard], questions: [StudyQuestion] = []) {
        self.title = title
        self.language = language
        self.day = day
        self.cards = cards
        self.questions = questions
    }

    public var appLanguage: AppLanguage { AppLanguage(rawValue: language) ?? .en }

    /// The card for `date`: another one each hour, moved on by `offset` taps of the
    /// widget's next button.
    public func cardIndex(at date: Date, offset: Int = 0) -> Int {
        guard !cards.isEmpty else { return 0 }
        let turn = Int(date.timeIntervalSince1970 / 3600) + offset
        return ((turn % cards.count) + cards.count) % cards.count
    }

    /// Shown in the widget gallery and until the app has been opened once.
    public static func sample(_ language: AppLanguage) -> StudySnapshot {
        func card(_ glyph: String, _ readings: String, _ meaning: L10nText,
                  _ word: String, _ wordReading: String, _ wordMeaning: L10nText) -> StudyCard {
            StudyCard(glyph: glyph, meaning: meaning[language], readings: readings,
                      word: word, wordReading: wordReading, wordMeaning: wordMeaning[language])
        }
        return StudySnapshot(title: "JLPT N5", language: language.rawValue, day: 0, cards: [
            card("山", "サン・やま", L10nText(ko: "메 산", ja: "やま", zh: "山", en: "mountain"),
                 "火山", "かざん", L10nText(ko: "화산", ja: "噴火する山", zh: "火山", en: "volcano")),
            card("花", "カ・はな", L10nText(ko: "꽃 화", ja: "はな", zh: "花朵", en: "flower"),
                 "花火", "はなび", L10nText(ko: "불꽃놀이", ja: "夜空に上げる火の花", zh: "烟花", en: "fireworks")),
            card("海", "カイ・うみ", L10nText(ko: "바다 해", ja: "うみ", zh: "大海", en: "sea"),
                 "海外", "かいがい", L10nText(ko: "해외", ja: "外国", zh: "海外", en: "overseas")),
            card("星", "セイ・ほし", L10nText(ko: "별 성", ja: "ほし", zh: "星星", en: "star"),
                 "火星", "かせい", L10nText(ko: "화성", ja: "太陽系の惑星", zh: "火星", en: "Mars")),
        ])
    }
}

/// The snapshot in the App Group shared with the widget (and, on the Watch, with
/// its complication).
public enum StudySnapshotStore {
    public static let appGroup = "group.com.cobyapp.kanjiwrite"
    private static let key = "studySnapshot2"
    private static let offsetKey = "widgetCardOffset"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    public static func save(_ snapshot: StudySnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: key)
    }

    public static func load() -> StudySnapshot? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(StudySnapshot.self, from: $0) }
    }

    /// The stored snapshot, or the sample in the device's language.
    public static func loadOrSample() -> StudySnapshot {
        if let stored = load(), !stored.cards.isEmpty { return stored }
        let code = Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en"
        return .sample(AppLanguage(rawValue: code) ?? .en)
    }

    /// How many times the widget's next button was tapped.
    public static var offset: Int {
        get { defaults?.integer(forKey: offsetKey) ?? 0 }
        set { defaults?.set(newValue, forKey: offsetKey) }
    }
}

/// A short round of reading questions, answered one at a time.
public struct QuizRound: Equatable, Sendable {
    public static let length = 10

    public let questions: [StudyQuestion]
    public private(set) var index = 0
    public private(set) var chosen: String?
    public private(set) var missed: [StudyQuestion] = []

    public init(from pool: [StudyQuestion], using rng: inout some RandomNumberGenerator) {
        questions = Array(pool.shuffled(using: &rng).prefix(Self.length))
    }

    public var current: StudyQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    public var isFinished: Bool { index >= questions.count }
    /// Right answers so far.
    public var score: Int { index + (chosen == nil ? 0 : 1) - missed.count }

    /// Answers the current question; nil if it is already answered.
    public mutating func choose(_ option: String) -> Bool? {
        guard chosen == nil, let current else { return nil }
        chosen = option
        let isRight = option == current.answer
        if !isRight { missed.append(current) }
        return isRight
    }

    public mutating func advance() {
        guard chosen != nil else { return }
        chosen = nil
        index += 1
    }
}
