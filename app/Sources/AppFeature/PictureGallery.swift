import DesignSystem
import SharedModels
import SwiftUI
import WritingCanvas

/// Every drawn kanji, one exam level at a time. Looking at the pictures alone and naming the
/// kanji is the exercise; the button at the top writes the kanji over all of them.
struct PictureGallery: View {
    let kanji: [Kanji]
    let onSelect: (Kanji) -> Void
    let onClose: () -> Void
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage("examType") private var examType: ExamType = .kanken
    @AppStorage("targetLevel") private var targetLevel: String = "10級"
    @State private var showsKanji = false
    /// The level picked here; the one being studied until then. Empty: in no level.
    @State private var picked: String?

    /// The levels with pictures, easiest first, then the kanji outside every level.
    private var levels: [String] {
        let found = Set(kanji.map { $0.level(for: examType)?.rawValue ?? "" })
        return (examType.levels.map(\.rawValue) + [""]).filter(found.contains)
    }

    var body: some View {
        let levels = levels
        let level = [picked, targetLevel].compactMap { $0 }.first(where: levels.contains) ?? levels.first ?? ""
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .compact ? 96 : 132), spacing: 12)], spacing: 12) {
                ForEach(kanji.filter { ($0.level(for: examType)?.rawValue ?? "") == level }) { item in
                    Button { onSelect(item) } label: { PictureView(item.literal, showsKanji: showsKanji) }
                        .buttonStyle(.bouncy)
                        .accessibilityLabel(item.literal)
                }
            }
            .padding(20)
            .readableWidth(sizeClass)
        }
        .id(level)      // a new level starts at its top
        .safeAreaInset(edge: .top) {
            VStack(spacing: 10) {
                OverlayHeader(title: L.pictureKanji[appLanguage], onClose: onClose)
                if levels.count > 1 { levelChips(levels, selected: level) }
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

    private func levelChips(_ levels: [String], selected: String) -> some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(levels, id: \.self) { level in
                        Button { picked = level } label: {
                            Text(level.isEmpty ? L.otherKanji[appLanguage] : level)
                                .font(.kawaii(15, weight: .bold, language: level.isEmpty ? appLanguage : .ja))
                                .foregroundStyle(level == selected ? .white : Palette.ink)
                                .padding(.horizontal, 16).frame(minHeight: 44)
                                .background(level == selected ? Palette.accent : Color.white, in: Capsule())
                        }
                        .buttonStyle(.bouncy)
                        .accessibilityAddTraits(level == selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .readableWidth(sizeClass)
            .onAppear { scroll.scrollTo(selected, anchor: .center) }
        }
    }
}
