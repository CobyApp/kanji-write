import SwiftUI

// Reusable kawaii-pastel building blocks shared by every screen. Each piece has
// one job, takes its colors explicitly, and carries no feature dependency.
// (The `Font.kawaii` cute-font helpers live in Fonts.swift.)

extension View {
    /// Wraps content in a white rounded card separated from the page by a
    /// hairline border (minimal — no drop shadow or tint).
    public func roundedCard(padding: CGFloat = 16, cornerRadius: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Palette.line, lineWidth: 1))
    }
}

/// A small candy-colored pill — used for JLPT / grade badges and filter chips.
public struct CandyChip: View {
    let text: String
    let soft: Color
    let accent: Color
    var selected: Bool

    public init(_ text: String, soft: Color, accent: Color, selected: Bool = false) {
        self.text = text
        self.soft = soft
        self.accent = accent
        self.selected = selected
    }

    public var body: some View {
        // Minimal: a single accent fill when selected, otherwise a neutral
        // surface pill with a hairline. The per-chip pastel colours are ignored.
        Text(text)
            .font(.kawaii(14, weight: .bold))
            .foregroundStyle(selected ? Color.white : Palette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(selected ? Palette.accent : Palette.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Palette.line, lineWidth: 1))
    }
}

/// A rounded pastel tile holding a single large kanji glyph.
public struct PastelTile: View {
    let glyph: String
    let soft: Color
    let accent: Color
    var size: CGFloat
    var fontSize: CGFloat

    public init(
        _ glyph: String, soft: Color, accent: Color,
        size: CGFloat = 60, fontSize: CGFloat = 34
    ) {
        self.glyph = glyph
        self.soft = soft
        self.accent = accent
        self.size = size
        self.fontSize = fontSize
    }

    public var body: some View {
        // Minimal: a neutral surface tile with an ink glyph and a hairline. The
        // per-tile pastel colours are ignored so kanji lists read as one calm
        // set rather than a rainbow.
        let corner = min(16, size * 0.26)
        return Text(glyph)
            .font(.kawaiiJP(fontSize, weight: .bold))
            .japaneseGlyphs()
            .foregroundStyle(Palette.ink)
            .opticalKanjiCenter(fontSize)
            .frame(width: size, height: size)
            .background(Palette.surface)
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(Palette.line, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// A section header with a small colored dot accent.
public struct SectionHeader: View {
    let title: String
    let accent: Color

    public init(_ title: String, accent: Color) {
        self.title = title
        self.accent = accent
    }

    public var body: some View {
        // Minimal: a plain section label, no coloured dot. The accent is kept in
        // the API but no longer drawn.
        Text(title)
            .font(.kawaii(14, weight: .bold))
            .foregroundStyle(Palette.inkSoft)
    }
}
