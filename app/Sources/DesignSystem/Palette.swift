import SwiftUI

/// Clean-but-warm palette shared across every screen: a soft warm paper page,
/// white cards lifted by a hairline + a whisper of shadow, near-black ink, a
/// confident pink accent for primary actions, and a curated set of soft pastels
/// used as gentle touches (icon wells, glyph tiles, chips, section dots, list
/// variety) so the app feels inviting to study in without reading as cluttered.
public enum Palette {
    // Page + card surfaces
    /// A soft, barely-warm paper tone — friendlier than a cold grey while still
    /// letting white cards read as raised.
    public static let background = Color(hex: 0xF7F4F6)
    public static let card = Color.white
    /// Hairline border that separates cards/controls from the page.
    public static let line = Color(hex: 0xECE8EC)
    /// Neutral fill for plain tiles/wells where a pastel would be too much.
    public static let surface = Color(hex: 0xF3F1F4)
    /// A very soft shadow tint for the gentle lift under cards.
    public static let shadow = Color(hex: 0x2A2036)

    // Pastel accent pairs (strong accent + its soft fill)
    public static let pink = Color(hex: 0xFF9EC4)
    public static let pinkSoft = Color(hex: 0xFFE3EE)
    public static let mint = Color(hex: 0x86E0BE)
    public static let mintSoft = Color(hex: 0xDCF7EE)
    public static let lavender = Color(hex: 0xC0A9FF)
    public static let lavenderSoft = Color(hex: 0xEBE3FF)
    public static let butter = Color(hex: 0xFFD36E)
    public static let butterSoft = Color(hex: 0xFFF2CE)
    public static let sky = Color(hex: 0x8FC9FF)
    public static let skySoft = Color(hex: 0xDCEEFF)
    public static let coral = Color(hex: 0xFFAF87)
    public static let coralSoft = Color(hex: 0xFFE8D8)
    public static let teal = Color(hex: 0x53C6DE)
    public static let tealSoft = Color(hex: 0xD4F1F7)
    public static let grape = Color(hex: 0xE087C0)
    public static let grapeSoft = Color(hex: 0xF9DFEF)

    // Text
    public static let ink = Color(hex: 0x1F2024)
    /// Secondary text — a neutral mid grey that clears 4.5:1 on white and on the
    /// page background.
    public static let inkSoft = Color(hex: 0x717178)

    // Text-safe versions of the pastel accents, for right/wrong labels and
    // counts written *in* the color (the pastels are ~2:1 on white). Each one
    // keeps its accent's hue but is darkened to clear the 4.5:1 WCAG AA line on
    // the white card surface, so accent-colored *text* stays legible.
    public static let mintDeep = Color(hex: 0x23865F)
    public static let pinkDeep = Color(hex: 0xC93A73)
    public static let coralDeep = Color(hex: 0xB65A2A)
    public static let lavenderDeep = Color(hex: 0x7458C9)
    public static let butterDeep = Color(hex: 0x8A6D00)
    public static let skyDeep = Color(hex: 0x1A6DB5)
    public static let tealDeep = Color(hex: 0x0E7D93)
    public static let grapeDeep = Color(hex: 0xA43C82)

    /// The text-safe (≥4.5:1 on white) tone for one of the pale accents, for use
    /// when an accent color is the *foreground* of readable text rather than a
    /// fill. Pale fills and large glanceable numbers keep their soft accent; a
    /// label or reading set in the accent should route through this so it stays
    /// legible. Unknown colors fall back to the standard ink.
    public static func readableText(_ accent: Color) -> Color {
        switch accent {
        case Self.pink: return pinkDeep
        case Self.mint: return mintDeep
        case Self.lavender: return lavenderDeep
        case Self.butter: return butterDeep
        case Self.sky: return skyDeep
        case Self.coral: return coralDeep
        case Self.teal: return tealDeep
        case Self.grape: return grapeDeep
        default: return ink
        }
    }

    // Primary brand accent — a single confident pink, used sparingly.
    public static let accent = Color(hex: 0xFF3D7F)

    /// Soft-fill + accent pairs cycled across kanji tiles and list rows so a long
    /// list has gentle variety (each glyph in its own soft pastel well) instead of
    /// a flat grey column — the touch of colour that makes browsing feel lively.
    /// The accents here feed the readable glyph/number, not the fill.
    public static let rotation: [(soft: Color, accent: Color)] = [
        (pinkSoft, pinkDeep),
        (skySoft, skyDeep),
        (mintSoft, mintDeep),
        (lavenderSoft, lavenderDeep),
        (butterSoft, butterDeep),
        (coralSoft, coralDeep),
        (tealSoft, tealDeep),
        (grapeSoft, grapeDeep),
    ]

    /// The full-strength colour of a pastel well, for tiles that hold a kanji. Ink
    /// reads on all of them.
    public static func vivid(_ soft: Color) -> Color {
        let pairs = [(pinkSoft, pink), (mintSoft, mint), (lavenderSoft, lavender), (butterSoft, butter),
                     (skySoft, sky), (coralSoft, coral), (tealSoft, teal), (grapeSoft, grape)]
        return pairs.first { $0.0 == soft }?.1 ?? soft
    }

    /// Stable tint for a given index so the same row always gets the same color.
    public static func tint(_ index: Int) -> (soft: Color, accent: Color) {
        rotation[((index % rotation.count) + rotation.count) % rotation.count]
    }
}

extension Color {
    /// 0xRRGGBB initializer for the palette literals above.
    public init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}
