import CoreText
import SharedModels
import SwiftUI
import UIKit

// Cute, embeddable OFL fonts bundled with the app, applied per script:
//   • Zen Maru Gothic — Latin / UI base
//   • Jua — Korean
//   • ZCOOL KuaiLe — Simplified Chinese (digits and Latin: rounded system face)
//   • Klee One — Japanese kanji / words / sentences (교과서체, matches the
//     KanjiVG stroke-order guide)
// The TTFs ship in this module's resource bundle and are registered once with
// Core Text at first use (framework-bundled fonts can't use Info.plist UIAppFonts).

public enum Fonts {
    private static let registerOnce: Void = {
        let files = [
            "ZenMaruGothic-Regular", "ZenMaruGothic-Bold", "Jua-Regular",
            "ZCOOLKuaiLe-Regular", "KleeOne-Regular",
        ]
        for file in files {
            guard let url = Bundle.module.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    /// Registers the bundled fonts exactly once. Safe to call repeatedly.
    public static func register() { _ = registerOnce }
}

private func isBold(_ weight: Font.Weight) -> Bool {
    weight == .bold || weight == .heavy || weight == .black || weight == .semibold
}

/// The neutral Latin/Japanese base face (Zen Maru Gothic).
private func baseFace(_ size: CGFloat, _ weight: Font.Weight) -> Font {
    .custom(isBold(weight) ? "ZenMaruGothic-Bold" : "ZenMaruGothic-Regular",
            size: size, relativeTo: textStyle(for: size))
}

/// ZCOOL KuaiLe draws 0 as a square (汉字 0 reads as 汉字口) and N5 as NS. The
/// rounded system face has no Chinese glyphs, so putting it first gives digits and
/// Latin to it and leaves every hanzi to ZCOOL.
private func chineseFace(_ size: CGFloat, _ weight: Font.Weight, scaled: Bool) -> Font {
    let size = scaled ? UIFontMetrics(forTextStyle: uiTextStyle(for: size)).scaledValue(for: size) : size
    let system = UIFont.systemFont(ofSize: size, weight: isBold(weight) ? .bold : .medium).fontDescriptor
    let rounded = system.withDesign(.rounded) ?? system
    let hanzi = UIFontDescriptor(fontAttributes: [.name: "ZCOOLKuaiLe-Regular"])
    return Font(UIFont(descriptor: rounded.addingAttributes([.cascadeList: [hanzi]]), size: size))
}

private func uiTextStyle(for size: CGFloat) -> UIFont.TextStyle {
    switch size {
    case ..<12: return .caption2
    case ..<14: return .footnote
    case ..<16: return .subheadline
    case ..<19: return .body
    case ..<23: return .title3
    case ..<28: return .title2
    default: return .title1
    }
}

/// The Dynamic Type style a fixed design size scales with. Every face used to
/// be a plain `.custom(_, size:)`, which ignores the reader's text-size
/// setting entirely.
private func textStyle(for size: CGFloat) -> Font.TextStyle {
    switch size {
    case ..<12: return .caption2
    case ..<14: return .footnote
    case ..<16: return .subheadline
    case ..<19: return .body
    case ..<23: return .title3
    case ..<28: return .title2
    default: return .title
    }
}

/// The current UI language, read from the same store as `@AppStorage("appLanguage")`.
private func uiLanguage() -> AppLanguage {
    AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "") ?? .en
}

extension Font {
    /// The app's UI type — automatically the current app language's face (Korean
    /// → Jua, Chinese → ZCOOL, else the base) so all interface text, including
    /// numbers, is one consistent font per language.
    public static func kawaii(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        kawaii(size, weight: weight, language: uiLanguage())
    }

    /// Explicit-language font: Korean → Jua, Chinese → ZCOOL KuaiLe, otherwise
    /// the base face.
    public static func kawaii(_ size: CGFloat, weight: Font.Weight = .regular,
                              language: AppLanguage) -> Font {
        Fonts.register()
        // Display numbers and headings above 30pt sit in fixed shapes (rings,
        // tiles); they keep their size, as in `kawaiiJP`.
        if size > 30 {
            switch language {
            case .ko: return .custom("Jua-Regular", fixedSize: size)
            case .zh: return chineseFace(size, weight, scaled: false)
            case .ja, .en:
                return .custom(isBold(weight) ? "ZenMaruGothic-Bold" : "ZenMaruGothic-Regular",
                               fixedSize: size)
            }
        }
        switch language {
        case .ko: return .custom("Jua-Regular", size: size, relativeTo: textStyle(for: size))
        case .zh: return chineseFace(size, weight, scaled: true)
        case .ja, .en: return baseFace(size, weight)
        }
    }

    /// The Japanese face for kanji / words / sentences — 교과서체 (Klee One),
    /// which matches the KanjiVG stroke-order guide. Single weight.
    public static func kawaiiJP(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Fonts.register()
        // Sentence- and word-sized Japanese scales with Dynamic Type. Display
        // glyphs (tiles, stroke guides) stay put: they are sized to a box, and
        // growing them would push the ink out of it.
        guard size <= 30 else { return .custom("KleeOne-Regular", fixedSize: size) }
        return .custom("KleeOne-Regular", size: size, relativeTo: textStyle(for: size))
    }
}

extension View {
    /// Optically center a single Klee One kanji inside a square box.
    ///
    /// Klee One ships without USE_TYPO_METRICS, so SwiftUI lays a glyph out in the
    /// tall hhea line box (asc 1160 / desc −288). That line box's center sits about
    /// 0.096em *above* the ink center of a typical kanji, so a glyph centered by
    /// its line box reads noticeably low. Nudging it up by ~0.09em lands the ink
    /// in the true center of the tile / trace / guide box.
    public func opticalKanjiCenter(_ fontSize: CGFloat) -> some View {
        offset(y: -fontSize * 0.09)
    }
}
