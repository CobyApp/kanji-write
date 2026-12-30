import Foundation

/// Which exam the app is oriented around. JLPT (levels N5→N1) or 漢検 Kanji
/// Kentei (10級→1級). Chosen in settings; drives level lists, ordering and
/// filtering across study / dictionary / quiz.
public enum ExamType: String, CaseIterable, Sendable, Codable {
    case jlpt
    case kanken

    /// Levels from easiest to hardest.
    public var levels: [ExamLevel] { ExamLevel.levels(for: self) }

    public var defaultLevel: ExamLevel { levels[0] }

    /// The currently selected exam, read from the shared `examType` default.
    /// Lets non-View code (reducers, helpers) resolve it without a Binding.
    public static var current: ExamType {
        UserDefaults.standard.string(forKey: "examType").flatMap(ExamType.init(rawValue:)) ?? .kanken
    }
}

/// A single kanji as shown in study screens. Pure value type — no persistence
/// or framework coupling.
public struct Kanji: Equatable, Identifiable, Sendable {
    public let id: Int
    public let literal: String
    public let strokeCount: Int
    public let grade: Int?
    public let jlptLevel: String?
    /// 漢検 (Kanji Kentei) level as a display label — "10級"…"2級", "準2級",
    /// "準1級", "1級". nil if not assigned to any level.
    public let kankenLevel: String?
    /// Every Kanken paper scope that includes this kanji.
    public let kankenMemberships: [String]
    /// Whether verified stroke-order paths are available for writing features.
    public let hasVerifiedStrokeOrder: Bool
    public let onReadings: [String]
    public let kunReadings: [String]
    /// KANGXI radical index (1…214), if known.
    public let radical: Int?

    public init(
        id: Int,
        literal: String,
        strokeCount: Int,
        grade: Int?,
        jlptLevel: String?,
        kankenLevel: String? = nil,
        kankenMemberships: [String]? = nil,
        hasVerifiedStrokeOrder: Bool = false,
        onReadings: [String],
        kunReadings: [String],
        radical: Int? = nil
    ) {
        self.id = id
        self.literal = literal
        self.strokeCount = strokeCount
        self.grade = grade
        self.jlptLevel = jlptLevel
        self.kankenLevel = kankenLevel
        self.kankenMemberships = kankenMemberships ?? kankenLevel.map { [$0] } ?? []
        self.hasVerifiedStrokeOrder = hasVerifiedStrokeOrder
        self.onReadings = onReadings
        self.kunReadings = kunReadings
        self.radical = radical
    }

    /// The KANGXI radical glyph (部首) for this kanji, if known.
    public var radicalGlyph: String? {
        radical.flatMap(kangxiRadical)
    }

    /// The kun readings as a learner expects to see them. KANJIDIC marks okurigana
    /// with a dot and affixes with a hyphen (た.べる, -がね); show た(べる), がね.
    public var kunReadingsForDisplay: [String] {
        var seen = Set<String>()
        return kunReadings.compactMap { raw in
            let parts = raw.replacingOccurrences(of: "-", with: "")
                .split(separator: ".", maxSplits: 1).map(String.init)
            let shown = parts.count == 2 ? "\(parts[0])(\(parts[1]))" : parts.first ?? ""
            return !shown.isEmpty && seen.insert(shown).inserted ? shown : nil
        }
    }

    /// This kanji's level for the given exam (jlptLevel or kankenLevel).
    public func level(for exam: ExamType) -> ExamLevel? {
        switch exam {
        case .jlpt: jlptLevel.flatMap(ExamLevel.init(rawValue:))
        case .kanken: kankenLevel.flatMap(ExamLevel.init(rawValue:))
        }
    }

    /// Whether this kanji is included in the requested exam level. The level
    /// knows its own exam, so JLPT equality and 漢検 membership are picked from it.
    public func belongs(to level: ExamLevel) -> Bool {
        switch level.exam {
        case .jlpt: jlptLevel == level.rawValue
        case .kanken: kankenMemberships.contains(level.rawValue)
        }
    }
}
