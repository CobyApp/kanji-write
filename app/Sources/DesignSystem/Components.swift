import SwiftUI

// Reusable kawaii-pastel building blocks shared by every screen. Each piece has
// one job, takes its colors explicitly, and carries no feature dependency.
// (The `Font.kawaii` cute-font helpers live in Fonts.swift.)

extension View {
    /// Wraps content in a white rounded card lifted off the warm page by a
    /// hairline plus a whisper of soft shadow — clean, but with gentle depth so
    /// cards feel tactile rather than flat.
    public func roundedCard(padding: CGFloat = 16, cornerRadius: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(cornerRadius: cornerRadius)
    }

    /// The shared card surface (white fill + hairline + soft shadow) without the
    /// padding, for call sites that lay out their own interior.
    public func softCard(cornerRadius: CGFloat = 16) -> some View {
        self
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Palette.line, lineWidth: 1))
            .shadow(color: Palette.shadow.opacity(0.05), radius: 10, y: 4)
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
        // Selected: the brand accent. Unselected: the chip's own soft pastel fill
        // with its readable deep tone for the label — colourful but legible.
        Text(text)
            .font(.kawaii(14, weight: .bold))
            .foregroundStyle(selected ? Color.white : Palette.readableText(accent))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(selected ? Palette.accent : soft)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : accent.opacity(0.28), lineWidth: 1))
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
        // A soft pastel well with a dark ink glyph — the colour makes the tile
        // inviting, the ink keeps the character crisp and readable.
        let corner = min(16, size * 0.26)
        return Text(glyph)
            .font(.kawaiiJP(fontSize, weight: .bold))
            .japaneseGlyphs()
            .foregroundStyle(Palette.ink)
            .opticalKanjiCenter(fontSize)
            .frame(width: size, height: size)
            .background(soft)
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(accent.opacity(0.22), lineWidth: 1)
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
        // A small coloured dot gives each section a quiet identity without
        // colouring the whole header.
        HStack(spacing: 7) {
            Circle().fill(accent).frame(width: 7, height: 7)
            Text(title)
                .font(.kawaii(14, weight: .bold))
                .foregroundStyle(Palette.inkSoft)
        }
    }
}
