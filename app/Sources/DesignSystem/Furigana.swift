import Foundation
import SharedModels
import SwiftUI

/// Runtime furigana (よみかた) generation. The bundled sentences store only the
/// Japanese text, so readings are produced on the fly with the system Japanese
/// tokenizer: each word's Latin transcription is converted to hiragana. Accuracy
/// follows the OS dictionary — good enough as a reading aid over example text.
public enum Furigana {
    /// A run of the sentence: `base` text plus its kana `reading` (nil for kana,
    /// punctuation, or when no reading is available).
    public struct Token: Equatable {
        public let base: String
        public let reading: String?
    }

    /// Everyday words the system tokenizer reads wrong or stiffly for a learner:
    /// お父さん as ちち, 四時 as よん, 何人 as なにじん, 私 as わたくし.
    static let everyday: [String: String] = [
        "私": "わたし", "明日": "あした", "明後日": "あさって", "一昨日": "おととい",
        "日本": "にほん", "日本語": "にほんご", "日本人": "にほんじん",
        "お父さん": "おとうさん", "お母さん": "おかあさん", "お兄さん": "おにいさん", "お姉さん": "おねえさん",
        "父さん": "とうさん", "母さん": "かあさん", "兄さん": "にいさん", "姉さん": "ねえさん",
        "何を": "なにを", "何が": "なにが", "何も": "なにも", "何か": "なにか", "何に": "なにに", "何人": "なんにん",
        "四時": "よじ", "七時": "しちじ", "九時": "くじ", "四月": "しがつ", "七月": "しちがつ", "九月": "くがつ",
        "四人": "よにん", "四年": "よねん", "四年生": "よねんせい", "一日中": "いちにちじゅう", "一年中": "いちねんじゅう",
        "二日": "ふつか", "三日": "みっか", "四日": "よっか", "五日": "いつか", "六日": "むいか",
        "七日": "なのか", "八日": "ようか", "九日": "ここのか", "十日": "とおか", "二十日": "はつか",
        "この間": "このあいだ",
    ]

    /// The longest everyday word starting at `start` and ending on a token boundary.
    private static func everydayWord(in text: NSString, at start: Int, ends: Set<Int>) -> (base: String, reading: String)? {
        for length in stride(from: min(4, text.length - start), through: 1, by: -1) where ends.contains(start + length) {
            let base = text.substring(with: NSRange(location: start, length: length))
            if let reading = everyday[base] { return (base, reading) }
        }
        return nil
    }

    /// Whether a line may start with `next`: closing punctuation stays with the text
    /// before it, and an opening bracket with the text after it (禁則処理).
    static func canBreak(before next: Token, after previous: Token) -> Bool {
        if let first = next.base.first, "、。，．・：；！？!?」』）】〉》…ー々ぁぃぅぇぉっゃゅょァィゥェォッャュョ".contains(first) { return false }
        if let last = previous.base.last, "「『（【〈《".contains(last) { return false }
        return true
    }

    /// `known` is a word whose reading is certain (the entry being shown); it wins
    /// over the tokenizer's guess, so 温い on the ぬるい page never says あたたかい.
    public static func tokens(_ text: String, known: (surface: String, reading: String)? = nil) -> [Token] {
        guard !text.isEmpty else { return [] }
        let ns = text as NSString
        let cf = text as CFString
        let full = CFRangeMake(0, CFStringGetLength(cf))
        let locale = Locale(identifier: "ja_JP") as CFLocale
        let tokenizer = CFStringTokenizerCreate(
            nil, cf, full, kCFStringTokenizerUnitWordBoundary, locale)

        var pieces: [(range: NSRange, reading: String?)] = []
        while CFStringTokenizerAdvanceToNextToken(tokenizer).rawValue != 0 {
            let r = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let range = NSRange(location: r.location, length: r.length)
            let base = ns.substring(with: range)
            var reading: String?
            if base.containsKanji,
               let attr = CFStringTokenizerCopyCurrentTokenAttribute(
                tokenizer, kCFStringTokenizerAttributeLatinTranscription),
               let latin = attr as? String {
                let kana = hiragana(from: latin)
                if !kana.isEmpty, kana != base { reading = kana }
            }
            pieces.append((range, reading))
        }

        let ends = Set(pieces.map { NSMaxRange($0.range) })
        var result: [Token] = []
        var lastEnd = 0
        for piece in pieces where piece.range.location >= lastEnd {
            // Preserve any gap (spaces / punctuation) before this token.
            if piece.range.location > lastEnd {
                result.append(Token(base: ns.substring(with: NSRange(
                    location: lastEnd, length: piece.range.location - lastEnd)), reading: nil))
            }
            var base = ns.substring(with: piece.range), reading = piece.reading
            if let known, let sure = knownReading(of: base, surface: known.surface, reading: known.reading) {
                reading = sure
            } else if let word = everydayWord(in: ns, at: piece.range.location, ends: ends) {
                (base, reading) = (word.base, word.reading)
            }
            result += trimmed(base, reading: reading)
            lastEnd = piece.range.location + (base as NSString).length
        }
        let total = CFStringGetLength(cf)
        if lastEnd < total {
            result.append(Token(base: ns.substring(with: NSRange(
                location: lastEnd, length: total - lastEnd)), reading: nil))
        }
        return result
    }

    /// The reading of `base` when it is `surface`, possibly inflected: the kana
    /// tail may differ (起きる/おきる → 起き is おき).
    static func knownReading(of base: String, surface: String, reading: String) -> String? {
        guard let lastKanji = surface.lastIndex(where: { String($0).containsKanji }) else { return nil }
        let stem = String(surface[...lastKanji]), tail = String(surface[surface.index(after: lastKanji)...])
        guard base.hasPrefix(stem), reading.hasSuffix(tail), reading.count > tail.count else { return nil }
        let rest = String(base.dropFirst(stem.count))
        guard !rest.containsKanji else { return nil }
        // 来る changes its own reading when it inflects; leave that to the tokenizer.
        guard rest == tail || !surface.hasSuffix("来る") else { return nil }
        return String(reading.dropLast(tail.count)) + rest
    }

    /// Ruby belongs over the kanji only: 貯め/ため becomes 貯(た) + め.
    static func trimmed(_ base: String, reading: String?) -> [Token] {
        guard let reading else { return [Token(base: base, reading: nil)] }
        var b = Array(base), r = Array(reading), head = "", tail = ""
        while b.count > 1, r.count > 1, b.last == r.last, !String(b.last!).containsKanji {
            tail = String(b.removeLast()) + tail
            r.removeLast()
        }
        while b.count > 1, r.count > 1, b.first == r.first, !String(b.first!).containsKanji {
            head += String(b.removeFirst())
            r.removeFirst()
        }
        return [Token(base: head, reading: nil), Token(base: String(b), reading: String(r)),
                Token(base: tail, reading: nil)].filter { !$0.base.isEmpty }
    }

    /// Which of `tokens` show the word (or kanji) the page is about. Matches on the
    /// part up to its last kanji, which survives inflection, preferring a place
    /// where it stands alone over one inside a longer compound.
    static func highlighted(_ tokens: [Token], word: String) -> Set<Int> {
        guard let lastKanji = word.lastIndex(where: { String($0).containsKanji }) else { return [] }
        let stem = Array(word[...lastKanji]), text = tokens.flatMap { Array($0.base) }
        guard text.count >= stem.count else { return [] }
        let starts = (0...(text.count - stem.count)).filter { Array(text[$0..<($0 + stem.count)]) == stem }
        func isKanji(_ i: Int) -> Bool { text.indices.contains(i) && String(text[i]).containsKanji }
        guard let start = starts.first(where: { !isKanji($0 - 1) && !isKanji($0 + stem.count) }) ?? starts.first
        else { return [] }
        var hit = Set<Int>(), at = 0
        for (index, token) in tokens.enumerated() {
            let end = at + token.base.count
            if at < start + stem.count, end > start { hit.insert(index) }
            at = end
        }
        return hit
    }

    private static func hiragana(from latin: String) -> String {
        let m = NSMutableString(string: latin) as CFMutableString
        CFStringTransform(m, nil, kCFStringTransformLatinHiragana, false)
        return (m as String)
    }
}

extension String {
    /// True if the string contains at least one CJK ideograph (kanji).
    fileprivate var containsKanji: Bool {
        unicodeScalars.contains { s in
            (0x4E00...0x9FFF).contains(s.value) ||  // CJK Unified
            (0x3400...0x4DBF).contains(s.value) ||  // Extension A
            (0xF900...0xFAFF).contains(s.value)     // Compatibility
        }
    }
}

/// Example text with furigana rendered as ruby (small kana above each kanji
/// word). Wraps across lines. Kana/punctuation runs show no ruby.
public struct RubyText: View {
    let text: String
    let size: CGFloat
    let color: Color
    let highlight: String?
    let highlightReading: String?

    /// `highlight` is the word or kanji the example illustrates, shown in the
    /// accent; pass its reading too when it is known for certain.
    public init(_ text: String, size: CGFloat = 18, color: Color = Palette.ink,
                highlight: String? = nil, highlightReading: String? = nil) {
        self.text = text
        self.size = size
        self.color = color
        self.highlight = highlight
        self.highlightReading = highlightReading
    }

    public var body: some View {
        let known = highlight.flatMap { word in highlightReading.map { (surface: word, reading: $0) } }
        let tokens = Furigana.tokens(text, known: known)
        let marked = highlight.map { Furigana.highlighted(tokens, word: $0) } ?? []
        return RubyFlow(spacing: 0, lineSpacing: 6) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                VStack(spacing: 1) {
                    // A zero-opacity placeholder keeps every base glyph on the same
                    // baseline whether or not it has a reading above it.
                    Text(token.reading ?? " ")
                        .font(.kawaii(size * 0.62, weight: .bold)).foregroundStyle(Palette.inkSoft)
                        .opacity(token.reading == nil ? 0 : 1)
                    Text(token.base)
                        .font(.kawaiiJP(size, weight: .bold)).foregroundStyle(marked.contains(index) ? Palette.pinkDeep : color)
                        .japaneseGlyphs()
                }
                .fixedSize()
                .layoutValue(key: StaysWithPrevious.self, value: index > 0
                    && !Furigana.canBreak(before: token, after: tokens[index - 1]))
            }
        }
    }
}

/// Marks a cell that must not start a line.
private struct StaysWithPrevious: LayoutValueKey {
    static let defaultValue = false
}

/// A word shown with its known reading as ruby above the whole surface (group
/// ruby). Falls back to just the surface when the reading is empty or identical
/// (kana-only words).
public struct RubyWord: View {
    let surface: String
    let reading: String
    let size: CGFloat

    public init(_ surface: String, reading: String, size: CGFloat = 20) {
        self.surface = surface
        self.reading = reading
        self.size = size
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !reading.isEmpty, reading != surface {
                Text(reading)
                    .font(.kawaii(size * 0.62, weight: .bold)).foregroundStyle(Palette.inkSoft)
            }
            Text(surface)
                .font(.kawaiiJP(size, weight: .bold)).foregroundStyle(Palette.ink)
                .japaneseGlyphs()
        }
    }
}

/// A minimal wrapping layout — lays children left-to-right, wrapping to a new
/// line when the row is full. Used to flow ruby word-cells.
struct RubyFlow: Layout {
    var spacing: CGFloat = 0
    var lineSpacing: CGFloat = 6

    /// Cells grouped into runs that may not be split across lines, then into rows.
    private func rows(_ subviews: Subviews, width: CGFloat) -> [(cells: [(Int, CGSize)], size: CGSize)] {
        var runs: [[(Int, CGSize)]] = []
        for (index, view) in subviews.enumerated() {
            let cell = (index, view.sizeThatFits(.unspecified))
            if view[StaysWithPrevious.self], !runs.isEmpty { runs[runs.count - 1].append(cell) } else { runs.append([cell]) }
        }
        var rows: [(cells: [(Int, CGSize)], size: CGSize)] = []
        for run in runs {
            let runWidth = run.reduce(0) { $0 + $1.1.width } + spacing * CGFloat(run.count - 1)
            let height = run.map(\.1.height).max() ?? 0
            if let row = rows.last, row.size.width + spacing + runWidth <= width {
                rows[rows.count - 1] = (row.cells + run, CGSize(
                    width: row.size.width + spacing + runWidth, height: max(row.size.height, height)))
            } else {
                rows.append((run, CGSize(width: runWidth, height: height)))
            }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(subviews, width: width)
        return CGSize(width: min(width, rows.map(\.size.width).max() ?? 0),
                      height: rows.reduce(0) { $0 + $1.size.height } + lineSpacing * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        // Half a point of slack: the bounds may be the rounded size measured above.
        for row in rows(subviews, width: bounds.width + 0.5) {
            var x = bounds.minX
            for (index, size) in row.cells {
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.size.height + lineSpacing
        }
    }
}
