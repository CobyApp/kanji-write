import DesignSystem
import SharedModels
import SwiftUI

/// The big study picture: the drawing by itself for a moment, then the kanji
/// writes itself over it. A tap switches between the two.
public struct MorphingPicture: View {
    private let kanji: String
    private let size: CGFloat
    @State private var showsKanji = false
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en

    public init(_ kanji: String, size: CGFloat) {
        self.kanji = kanji
        self.size = size
    }

    public var body: some View {
        Button { showsKanji.toggle() } label: {
            PictureView(kanji, size: size, showsKanji: showsKanji)
        }
        .buttonStyle(.bouncy)
        .task(id: kanji) {
            showsKanji = false
            try? await Task.sleep(for: .seconds(1.1))
            if !Task.isCancelled { showsKanji = true }
        }
        .accessibilityLabel("\(kanji), \(PictureBook.shared.pictures[kanji]?.story(appLanguage) ?? "")")
    }
}

/// 日 + 月: the pictures a kanji is built from, side by side.
public struct PictureParts: View {
    private let parts: [String]
    private let size: CGFloat

    public init(_ parts: [String], size: CGFloat = 64) {
        self.parts = parts
        self.size = size
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 {
                    Image(systemName: "plus").font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Palette.inkSoft).frame(height: size)
                }
                VStack(spacing: 4) {
                    PictureView(part, size: size)
                    Text(part).font(.kawaiiJP(17, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(parts.joined(separator: " + "))
    }
}
