import SharedModels
import SwiftUI

// Compiled into the app (WritingCanvas), the iPhone widget and the Watch app, so
// nothing here may depend on DesignSystem.

/// The dark of the strokes, as `Palette.ink`.
private let pictureInk = colour(0x1F2024)
private func colour(_ hex: UInt32) -> Color {
    Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}

/// A hand-drawn picture that turns into a kanji. It is drawn in the same 109x109
/// space as the strokes, so the character lands exactly on the drawing. Built by
/// `data-pipeline/scripts/build_pictures.py`.
public struct KanjiPicture: Decodable, Sendable {
    struct Mark: Decodable, Sendable {
        let d: String?          // a path…
        let k: Int?             // …or one of the kanji's own strokes
        let f: String?          // fill colour
        let s: String?          // stroke colour
        let w: Double?
    }
    let bg: String
    let shapes: [Mark]
    let strokes: [String]
    let story: [String: String]

    public func story(_ language: AppLanguage) -> String { story[language.glossKey] ?? story["en"] ?? "" }
}

/// Every picture, and the kanji put together from pictures (明 = 日 + 月).
public struct PictureBook: Decodable, Sendable {
    public let pictures: [String: KanjiPicture]
    public let builds: [String: String]

    public static let shared: PictureBook = {
        guard let url = Bundle.module.url(forResource: "pictures", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(PictureBook.self, from: data)
        else { return PictureBook(pictures: [:], builds: [:]) }
        return book
    }()

    /// The kanji with a picture, in a fixed order.
    public var drawn: [String] { pictures.keys.sorted() }

    /// Picture → kanji questions, four drawn kanji to choose from.
    public func questions(_ count: Int, _ language: AppLanguage, using rng: inout some RandomNumberGenerator) -> [StudyQuestion] {
        let pool = drawn
        guard pool.count >= 4 else { return [] }
        return pool.shuffled(using: &rng).prefix(count).map { kanji in
            let others = pool.filter { $0 != kanji }.shuffled(using: &rng).prefix(3)
            return StudyQuestion(word: kanji, meaning: pictures[kanji]?.story(language) ?? "", answer: kanji,
                                 options: ([kanji] + others).shuffled(using: &rng))
        }
    }

    /// The drawn kanji this one is built from, in reading order. Empty when it has
    /// its own picture or no hand-picked combination.
    public func parts(of kanji: String) -> [String] { builds[kanji].map { $0.map(String.init) } ?? [] }
}

/// A picture ready to paint: parsed once, not on every frame.
private struct ParsedPicture {
    struct Layer { let path: Path; let fill: Color?; let stroke: Color?; let width: CGFloat }
    let background: Color
    let layers: [Layer]
    let strokes: [Path]

    init(_ picture: KanjiPicture) {
        func path(_ d: String) -> Path { SVGPath.path(from: SVGPath.parse(d)) }
        func paint(_ hex: String?) -> Color? { hex.flatMap { UInt32($0, radix: 16) }.map(colour) }
        let strokes = picture.strokes.map(path)
        self.strokes = strokes
        background = paint(picture.bg) ?? .clear
        layers = picture.shapes.compactMap { mark in
            let shape = mark.d.map(path) ?? mark.k.flatMap { strokes.indices.contains($0) ? strokes[$0] : nil }
            guard let shape else { return nil }
            return Layer(path: shape, fill: paint(mark.f), stroke: paint(mark.s), width: mark.w ?? 1)
        }
    }

    @MainActor private static var cache: [String: ParsedPicture] = [:]
    @MainActor static func named(_ kanji: String) -> ParsedPicture? {
        if let hit = cache[kanji] { return hit }
        guard let picture = PictureBook.shared.pictures[kanji] else { return nil }
        let parsed = ParsedPicture(picture)
        cache[kanji] = parsed
        return parsed
    }
}

/// Paints the drawing with the first `progress` strokes of the kanji over it.
private struct PictureCanvas: View, Animatable {
    let picture: ParsedPicture
    var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 109, y: size.height / 109)
            for layer in picture.layers {
                if let fill = layer.fill { context.fill(layer.path, with: .color(fill)) }
                if let stroke = layer.stroke {
                    context.stroke(layer.path, with: .color(stroke),
                                   style: StrokeStyle(lineWidth: layer.width, lineCap: .round, lineJoin: .round))
                }
            }
            for (index, path) in picture.strokes.enumerated() {
                let part = min(max(progress - Double(index), 0), 1)
                guard part > 0 else { continue }
                context.stroke(part < 1 ? path.trimmedPath(from: 0, to: part) : path, with: .color(pictureInk),
                               style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round))
            }
        }
        .background(picture.background)
    }
}

/// The picture for a kanji. `showsKanji` draws the character over it stroke by
/// stroke, or takes it away again.
public struct PictureView: View {
    private let kanji: String
    private let size: CGFloat?
    private let showsKanji: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ kanji: String, size: CGFloat? = nil, showsKanji: Bool = false) {
        self.kanji = kanji
        self.size = size
        self.showsKanji = showsKanji
    }

    public var body: some View {
        if let picture = ParsedPicture.named(kanji) {
            let count = Double(picture.strokes.count)
            PictureCanvas(picture: picture, progress: showsKanji ? count : 0)
                .animation(reduceMotion ? nil : showsKanji ? .easeInOut(duration: min(1.6, 0.35 + count * 0.16))
                           : .easeOut(duration: 0.3), value: showsKanji)
                .aspectRatio(1, contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: (size ?? 110) * 0.2, style: .continuous))
        }
    }
}
