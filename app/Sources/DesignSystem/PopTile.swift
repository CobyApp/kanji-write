import SharedModels
import SwiftUI

/// The flat, saturated colours of Home and the speed quiz. Dark ink reads on every
/// one of them (≥ 7:1), so they carry text; the oversized kanji on top is white.
public enum Pop: CaseIterable, Sendable {
    case pink, blue, yellow, mint, violet, coral

    public var color: Color {
        switch self {
        case .pink: Color(hex: 0xFF93BA)
        case .blue: Color(hex: 0x8AC2FF)
        case .yellow: Color(hex: 0xFFD94F)
        case .mint: Color(hex: 0x78DEB5)
        case .violet: Color(hex: 0xBDA8FF)
        case .coral: Color(hex: 0xFFA57F)
        }
    }

    public static func cycle(_ index: Int) -> Pop {
        allCases[((index % allCases.count) + allCases.count) % allCases.count]
    }
}

/// A big kanji used as the picture on a tile. The heavy rounded face matches the
/// app icon. Decoration: the tile's title says the same thing in words.
public struct PopGlyph: View {
    let glyph: String
    let size: CGFloat

    public init(_ glyph: String, size: CGFloat) {
        self.glyph = glyph
        self.size = size
    }

    public var body: some View {
        Text(glyph)
            .font(.kawaii(size, weight: .bold, language: .ja)).japaneseGlyphs()
            .foregroundStyle(.white)
            .lineLimit(1).fixedSize()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A block of colour with its name in the top corner and a kanji running off the
/// bottom one.
public struct PopTile: View {
    let glyph: String
    let title: String
    let subtitle: String?
    let pop: Pop
    let badge: Int?
    let height: CGFloat
    let action: () -> Void
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en

    public init(_ glyph: String, title: String, subtitle: String? = nil, pop: Pop,
                badge: Int? = nil, height: CGFloat = 148, action: @escaping () -> Void) {
        self.glyph = glyph
        self.title = title
        self.subtitle = subtitle
        self.pop = pop
        self.badge = badge
        self.height = height
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.kawaii(18, weight: .bold, language: appLanguage))
                    .foregroundStyle(Palette.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.kawaii(13, weight: .bold, language: appLanguage))
                        .foregroundStyle(Palette.ink.opacity(0.75))
                }
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .padding(.trailing, badge == nil ? 0 : 26)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
            .background(alignment: .bottomTrailing) {
                PopGlyph(glyph, size: height * 0.68)
                    .offset(x: height * 0.07, y: height * 0.09)
            }
            .background(pop.color)
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text("\(badge)")
                        .font(.kawaii(14, weight: .bold)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9).frame(minWidth: 28, minHeight: 28)
                        .background(Palette.ink, in: Capsule())
                        .padding(12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.bouncy)
        .accessibilityElement(children: .combine)
    }
}
