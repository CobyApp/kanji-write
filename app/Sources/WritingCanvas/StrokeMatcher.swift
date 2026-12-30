import CoreGraphics
import Foundation

/// Checks one handwritten stroke against the kanji's own, in KanjiVG's 109x109 space.
public enum StrokeMatcher {
    public enum Verdict: Equatable, Sendable {
        case right
        /// The right line, drawn from the wrong end.
        case backwards
        /// A stroke of this kanji, but its turn comes later.
        case tooEarly
        case wrong
    }

    private static let samples = 24

    /// Where a stroke runs: evenly spaced points along its path.
    public static func points(_ d: String) -> [CGPoint] {
        var out: [CGPoint] = []
        for command in SVGPath.parse(d) {
            switch command {
            case let .move(p), let .line(p): out.append(p)
            case let .cubic(a, b, end):
                guard let start = out.last else { continue }
                for step in 1...16 {
                    let t = CGFloat(step) / 16, u = 1 - t
                    let (w0, w1, w2, w3) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                    out.append(CGPoint(x: w0 * start.x + w1 * a.x + w2 * b.x + w3 * end.x,
                                       y: w0 * start.y + w1 * a.y + w2 * b.y + w3 * end.y))
                }
            case .close: break
            }
        }
        return resampled(out)
    }

    /// Judges `drawn` as the stroke number `index` of `strokes`.
    public static func judge(_ drawn: [CGPoint], as index: Int, of strokes: [String]) -> Verdict {
        guard strokes.indices.contains(index), !drawn.isEmpty else { return .wrong }
        let mine = resampled(drawn)
        let target = points(strokes[index])
        let error = distance(mine, target)
        // A later stroke that fits clearly better was meant, even where strokes lie
        // close enough together to pass for each other.
        let later = strokes.dropFirst(index + 1).map(points).filter { fits(mine, $0) }
            .map { distance(mine, $0) }.min() ?? .infinity
        if fits(mine, target), error <= later + 5 { return .right }
        if later < .infinity { return .tooEarly }
        if fits(mine.reversed(), target) { return .backwards }
        return .wrong
    }

    private static func fits(_ mine: [CGPoint], _ target: [CGPoint]) -> Bool {
        guard let start = mine.first, let end = mine.last, let from = target.first, let to = target.last else { return false }
        let long = length(target), drawn = length(mine)
        guard drawn > long * 0.45 - 4, drawn < long * 1.8 + 14 else { return false }
        guard gap(start, from) < 25, gap(end, to) < 25, distance(mine, target) < 15 else { return false }
        // Which way it runs. A dot has no direction worth checking.
        let a = CGVector(dx: end.x - start.x, dy: end.y - start.y), b = CGVector(dx: to.x - from.x, dy: to.y - from.y)
        let (la, lb) = (hypot(a.dx, a.dy), hypot(b.dx, b.dy))
        guard la > 6, lb > 10 else { return true }
        return (a.dx * b.dx + a.dy * b.dy) / (la * lb) > 0.6
    }

    private static func gap(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    private static func length(_ p: [CGPoint]) -> CGFloat { zip(p, p.dropFirst()).reduce(0) { $0 + gap($1.0, $1.1) } }

    private static func distance(_ a: [CGPoint], _ b: [CGPoint]) -> CGFloat {
        guard a.count == b.count, !a.isEmpty else { return .infinity }
        return zip(a, b).reduce(0) { $0 + gap($1.0, $1.1) } / CGFloat(a.count)
    }

    private static func resampled(_ p: [CGPoint]) -> [CGPoint] {
        guard let first = p.first else { return [] }
        let total = length(p)
        guard total > 0 else { return Array(repeating: first, count: samples) }
        var out = [first]
        var walked: CGFloat = 0, i = 1
        for step in 1..<samples {
            let goal = total * CGFloat(step) / CGFloat(samples - 1)
            while i < p.count - 1, walked + gap(p[i - 1], p[i]) < goal { walked += gap(p[i - 1], p[i]); i += 1 }
            let piece = gap(p[i - 1], p[i])
            let t = piece > 0 ? min(1, (goal - walked) / piece) : 1
            out.append(CGPoint(x: p[i - 1].x + (p[i].x - p[i - 1].x) * t, y: p[i - 1].y + (p[i].y - p[i - 1].y) * t))
        }
        return out
    }
}
