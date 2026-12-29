import DesignSystem
import SharedModels
import SwiftUI
import WritingCanvas

/// Every drawn kanji on one page. Looking at the pictures alone and naming the
/// kanji is the exercise; the button at the top writes the kanji over all of them.
struct PictureGallery: View {
    let kanji: [Kanji]
    let onSelect: (Kanji) -> Void
    let onClose: () -> Void
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showsKanji = false

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .compact ? 96 : 132), spacing: 12)], spacing: 12) {
                ForEach(kanji) { item in
                    Button { onSelect(item) } label: { PictureView(item.literal, showsKanji: showsKanji) }
                        .buttonStyle(.bouncy)
                        .accessibilityLabel(item.literal)
                }
            }
            .padding(20)
            .readableWidth(sizeClass)
        }
        .safeAreaInset(edge: .top) {
            VStack(spacing: 10) {
                OverlayHeader(title: L.pictureKanji[appLanguage], onClose: onClose)
                Button { showsKanji.toggle() } label: {
                    Text(showsKanji ? L.hideKanji[appLanguage] : L.showKanji[appLanguage])
                        .font(.kawaii(16, weight: .bold, language: appLanguage))
                        .foregroundStyle(showsKanji ? Palette.ink : .white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(showsKanji ? Color.white : Palette.ink, in: Capsule())
                }
                .buttonStyle(.bouncy)
                .padding(.horizontal, 20).readableWidth(sizeClass)
            }
            .padding(.bottom, 8)
            .background(Palette.background)
        }
        .background(Palette.background.ignoresSafeArea())
        .transition(.scale(scale: 0.97).combined(with: .opacity))
    }
}
