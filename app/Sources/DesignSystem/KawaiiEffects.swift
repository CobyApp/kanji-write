import SharedModels
import SwiftUI

// Playful motion + decoration shared across the home and study screens: a
// springy button style, an animated progress ring, drifting pastel blobs for a
// lively background, and a pop-in appear modifier. All decoration-only and
// dependency-free.

/// A button style that springs inward on press for a bouncy, tactile feel, and
/// lifts a touch on pointer hover (iPad pointer / Mac Catalyst).
public struct BouncyButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        BouncyLabel(configuration: configuration)
    }

    /// A small wrapper so the style can hold hover state (ButtonStyle itself
    /// can't). Minimal: a restrained press dim + slight shrink, no bouncy
    /// overshoot or hover brightening.
    private struct BouncyLabel: View {
        let configuration: Configuration
        @State private var hovering = false
        var body: some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.6 : 1)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}

extension ButtonStyle where Self == BouncyButtonStyle {
    public static var bouncy: BouncyButtonStyle { BouncyButtonStyle() }
}

/// A circular progress ring with a candy gradient sweep and a rounded cap. The
/// ring animates from zero on appear. Any content (a number, an emoji) sits in
/// the center via the trailing closure.
public struct ProgressRing<Center: View>: View {
    let progress: Double
    let size: CGFloat
    let lineWidth: CGFloat
    let colors: [Color]
    let center: Center

    @State private var animated = false

    public init(
        progress: Double, size: CGFloat = 150, lineWidth: CGFloat = 16,
        colors: [Color] = [Palette.pink, Palette.lavender, Palette.sky, Palette.mint, Palette.pink],
        @ViewBuilder center: () -> Center
    ) {
        self.progress = max(0, min(1, progress))
        self.size = size
        self.lineWidth = lineWidth
        self.colors = colors
        self.center = center()
    }

    private var gradient: AngularGradient {
        AngularGradient(colors: colors, center: .center)
    }

    private var sweep: AngularGradient {
        // A soft candy sweep for the progress arc — pink into warm pastels — so
        // the hero ring feels rewarding rather than a flat bar.
        AngularGradient(
            colors: [Palette.accent, Palette.grape, Palette.lavender, Palette.sky,
                     Palette.mint, Palette.accent],
            center: .center, startAngle: .degrees(-90), endAngle: .degrees(270))
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.line, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: animated ? progress : 0)
                .stroke(sweep, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
        .frame(width: size, height: size)
        .onAppear {
            // One-shot fill-in only — no perpetual sweep/glow redraws.
            withAnimation(.spring(response: 1.0, dampingFraction: 0.72).delay(0.15)) {
                animated = true
            }
        }
    }
}

/// Soft pastel blobs, a decorative backdrop behind card content. Static: the
/// former drift animation redrew five large blurred circles every frame,
/// compounding the aurora's main-thread cost. Non-interactive, safe-area
/// ignoring.
public struct FloatingBlobs: View {
    public init() {}
    // Decoration removed in the minimal redesign — the page is a clean neutral
    // surface with no drifting pastel blobs. Kept as a no-op so call sites that
    // still layer it need no change.
    public var body: some View { EmptyView() }
}

/// Springy pop-in on appear (scale + fade), optionally staggered by `delay`.
private struct PopIn: ViewModifier {
    let delay: Double
    @State private var shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(delay: Double, animated: Bool) {
        self.delay = delay
        // Start visible when the entrance is off, so the row paints on its very
        // first frame instead of fading up from nothing.
        _shown = State(initialValue: !animated)
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown ? 1 : 0.82)
            .opacity(shown ? 1 : 0)
            .onAppear {
                guard !shown else { return }
                // Reduce Motion: appear in place, no scale.
                if reduceMotion { shown = true; return }
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72).delay(delay)) {
                    shown = true
                }
            }
    }
}

extension View {
    /// Springy scale+fade entrance. Stagger a list by passing increasing delays.
    ///
    /// Pass `animated: false` for anything that can appear as a result of
    /// scrolling. In a `LazyVStack` a row is built the moment it scrolls into
    /// view, so an entrance animation there starts every row at opacity 0 —
    /// scroll quickly and you outrun it, leaving a screen of blank rows.
    /// The entrance is for the first paint, not for scrolling.
    public func popIn(delay: Double = 0, animated: Bool = true) -> some View {
        modifier(PopIn(delay: delay, animated: animated))
    }

    /// Entrance for a row at `index`: animated only for the rows already on
    /// screen at first paint, instant for everything scrolling in behind them.
    public func popInRow(_ index: Int, step: Double = 0.03,
                         onscreen: Int = 12) -> some View {
        popIn(delay: Double(min(index, onscreen)) * step, animated: index < onscreen)
    }
}

/// A slow, gentle scale pulse — subtle "breathing" for hero elements.
private struct Breathe: ViewModifier {
    let amount: CGFloat
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        // Minimal redesign: no perpetual breathing pulse.
        content
    }
}

extension View {
    /// No-op in the minimal redesign (was a slow continuous scale pulse).
    public func breathe(_ amount: CGFloat = 1.04) -> some View { modifier(Breathe(amount: amount)) }
}

/// A soft pastel mesh-gradient backdrop (candy aurora). Rendered statically: a
/// per-frame `TimelineView(.animation)` redraw of a full-screen mesh kept the
/// main thread busy on every screen (worst on Mac), which made buttons feel
/// laggy and dropped taps. A still gradient looks nearly identical and costs
/// nothing to keep on screen.
public struct AuroraBackground: View {
    public init() {}

    // Minimal redesign: the candy mesh gradient is replaced by a flat neutral
    // page. Kept as a view (rather than deleting all call sites) so every screen
    // that layered the aurora now simply gets the clean background.
    public var body: some View {
        Palette.background
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// A one-shot confetti burst that rains pastel pieces down and fades out.
/// Deterministic (seeded by index) so it needs no random source.
public struct ConfettiView: View {
    let count: Int
    @State private var fall = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(count: Int = 44) { self.count = count }

    public var body: some View {
        GeometryReader { geo in
            ForEach(0..<(reduceMotion ? 0 : count), id: \.self) { i in
                let x = CGFloat((i * 61) % 100) / 100
                RoundedRectangle(cornerRadius: 3)
                    .fill([Palette.accent, .white, Pop.blue.color, Pop.mint.color, Pop.violet.color][i % 5])
                    .frame(width: 10, height: CGFloat(12 + (i * 7) % 10))
                    .rotationEffect(.degrees(fall ? Double(200 + (i * 53) % 400) : 0))
                    .position(x: geo.size.width * x, y: fall ? geo.size.height + 40 : -30)
                    .animation(.easeIn(duration: 1.6 + Double(i % 7) * 0.2).delay(Double(i % 9) * 0.07),
                               value: fall)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fall = true }
    }
}

/// A looping celebratory bounce + wiggle for a badge/emoji on completion screens.
private struct Celebrate: ViewModifier {
    @State private var animate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        // Minimal redesign: no celebratory bounce/wiggle.
        content
    }
}

extension View {
    /// A never-ending celebratory bounce+wiggle (for 🎉 on done screens).
    public func celebrate() -> some View { modifier(Celebrate()) }
}

/// A pulsing ring of sparkles radiating outward — a flourish behind completion
/// badges.
public struct Sparkles: View {
    var count = 10
    var radius: CGFloat = 66
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(count: Int = 10, radius: CGFloat = 66) {
        self.count = count
        self.radius = radius
    }

    // Minimal redesign: no sparkle flourish. No-op so completion badges that
    // place it behind themselves need no change.
    public var body: some View {
        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
    }
}
