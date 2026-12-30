import CoreGraphics
import Foundation
import WritingCanvas

/// 획순 연습: each kanji is written three times, with less help every time, and every
/// stroke is checked as it is drawn. A kanji that needed help from memory comes
/// back at the end of the round.
public struct StrokeCoach: Equatable, Sendable {
    public enum Step: Int, CaseIterable, Sendable {
        /// Over the faint kanji, the next stroke in colour.
        case trace
        /// Only the point where the next stroke starts.
        case dots
        /// Nothing but the meaning and the readings.
        case memory
    }

    public struct Card: Equatable, Identifiable, Sendable {
        public let item: PracticeItem
        public let strokes: [String]
        public var id: Int { item.id }

        public init(item: PracticeItem, strokes: [String]) {
            self.item = item
            self.strokes = strokes
        }
    }

    public private(set) var queue: [Card]
    public let total: Int
    public private(set) var step: Step = .trace
    /// Strokes written so far in this step.
    public private(set) var stroke = 0
    /// Wrong tries at the current stroke.
    public private(set) var misses = 0
    public private(set) var verdict: StrokeMatcher.Verdict?
    /// Counts every stroke judged, so the same verdict twice still shows.
    public private(set) var tries = 0
    /// The learner asked to see the current stroke.
    public private(set) var showsStroke = false
    /// Kanji written from memory without help the first time.
    public private(set) var clean = 0
    /// Kanji that needed help at least once.
    public private(set) var helped: [PracticeItem] = []
    private var neededHelp = false
    private var repeats: Set<Int> = []

    public init(_ cards: [Card]) {
        queue = cards.filter { !$0.strokes.isEmpty }
        total = queue.count
    }

    public var card: Card? { queue.first }
    public var isFinished: Bool { queue.isEmpty }
    public var done: Int { total - Set(queue.map(\.id)).count }
    /// Every stroke of this step is on the page.
    public var stepIsDone: Bool { card.map { stroke >= $0.strokes.count } ?? false }
    public var kanjiIsDone: Bool { stepIsDone && step == .memory }
    /// Needed help, so it returns at the end of the round (once).
    public var comesBack: Bool { neededHelp && card.map { !repeats.contains($0.id) } ?? false }
    /// The current stroke is drawn on the board as a help.
    public var highlightsStroke: Bool { !stepIsDone && (step == .trace || showsStroke || misses >= 2) }
    public var showsStart: Bool { !stepIsDone && (step == .dots || highlightsStroke) }

    public mutating func draw(_ points: [CGPoint]) {
        guard let card, !stepIsDone else { return }
        let result = StrokeMatcher.judge(points, as: stroke, of: card.strokes)
        verdict = result
        tries += 1
        guard result == .right else {
            misses += 1
            if misses >= 2, step == .memory { neededHelp = true }
            return
        }
        stroke += 1
        misses = 0
        showsStroke = false
    }

    public mutating func showStroke() {
        guard !stepIsDone else { return }
        showsStroke = true
        if step == .memory { neededHelp = true }
    }

    /// On to the next step, or the next kanji after the last one.
    public mutating func advance() {
        guard stepIsDone else { return }
        if let next = Step(rawValue: step.rawValue + 1) { begin(next) } else { finishKanji() }
    }

    /// Leaves this kanji without writing it.
    public mutating func skip() {
        guard let card else { return }
        queue.removeAll { $0.id == card.id }
        beginKanji()
    }

    /// Writes this step again from the first stroke.
    public mutating func restartStep() { begin(step) }

    private mutating func finishKanji() {
        let card = queue.removeFirst()
        if neededHelp {
            if !helped.contains(card.item) { helped.append(card.item) }
            if repeats.insert(card.id).inserted { queue.append(card) }
        } else if !repeats.contains(card.id) {
            clean += 1
        }
        beginKanji()
    }

    private mutating func beginKanji() {
        neededHelp = false
        // A kanji that comes back only has to be written from memory.
        begin(card.map { repeats.contains($0.id) } == true ? .memory : .trace)
    }

    private mutating func begin(_ next: Step) {
        step = next
        stroke = 0
        misses = 0
        verdict = nil
        showsStroke = false
    }
}
