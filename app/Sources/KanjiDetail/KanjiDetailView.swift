import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI
import WritingCanvas

public struct KanjiDetailView: View {
    @Bindable public var store: StoreOf<KanjiDetailFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage("examType") private var examType: ExamType = .kanken
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss

    public init(store: StoreOf<KanjiDetailFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header.popIn(delay: 0.02)
                    pictureSection
                    readings.popIn(delay: 0.09)
                    if !store.words.isEmpty { wordsSection.popIn(delay: 0.16) }
                    if !store.sentences.isEmpty { sentencesSection.popIn(delay: 0.22) }
                    if !store.strokePaths.isEmpty { strokeOrderSection.popIn(delay: 0.28) }
                }
                .padding(16)
                .readableWidth(sizeClass)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            // 단어장(보관함) toggle — the kanji joins the same collection the Home
            // 단어장 manages.
            NavHeader(title: store.kanji.literal, onBack: { dismiss() }) {
                CircleButton(store.isBookmarked ? "bookmark.fill" : "bookmark", size: 34) {
                    store.send(.toggleBookmark)
                }
                .accessibilityLabel(store.isBookmarked ? L.addedToWordbook[appLanguage] : L.addToWordbook[appLanguage])
            }
            .background(Palette.background)
        }
        .safeAreaInset(edge: .bottom) {
            if store.siblings.count > 1 {
                PagerBar(language: appLanguage, hasPrev: store.hasPrev, hasNext: store.hasNext) {
                    store.send(.showSibling(delta: $0))
                }
            }
        }
        .task { store.send(.onAppear) }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 18) {
            PastelTile(store.kanji.literal, soft: Palette.pinkSoft, accent: Palette.pink,
                       size: 96, fontSize: 60)
                .breathe(1.03)
            VStack(alignment: .leading, spacing: 10) {
                Text(localizedGloss(store.glosses, appLanguage) ?? "")
                    .font(.kawaii(24, weight: .bold, language: appLanguage))
                    .foregroundStyle(Palette.ink)
                HStack(spacing: 8) {
                    // The level tag follows the active exam — 漢検 급수 or JLPT レベル.
                    if let level = store.kanji.level(for: examType) {
                        CandyChip(level.label, soft: Palette.skySoft, accent: Palette.sky)
                    }
                    if let radical = store.kanji.radicalGlyph {
                        CandyChip("\(L.radical[appLanguage]) \(radical)",
                                  soft: Palette.mintSoft, accent: Palette.mint)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .roundedCard()
    }

    /// How to remember the shape: its picture and story, or the pictures of the
    /// kanji it is put together from.
    @ViewBuilder
    private var pictureSection: some View {
        let literal = store.kanji.literal
        let parts = PictureBook.shared.parts(of: literal)
        if let picture = PictureBook.shared.pictures[literal] {
            HStack(spacing: 16) {
                MorphingPicture(literal, size: 132)
                Text(picture.story(appLanguage))
                    .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .roundedCard()
        } else if !parts.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(L.builtFrom[appLanguage], accent: Palette.pink)
                PictureParts(parts, size: 72)
            }
            .roundedCard()
        }
    }

    private var readings: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(L.readings[appLanguage], accent: Palette.pink)
            // On and kun are both readings — same weight and ink so neither reads
            // as more important; the label is the quiet part that lets you scan.
            if !store.kanji.onReadings.isEmpty {
                readingRow(L.onReading[appLanguage], store.kanji.onReadings)
            }
            if !store.kanji.kunReadings.isEmpty {
                readingRow(L.kunReading[appLanguage], store.kanji.kunReadingsForDisplay)
            }
        }
        .roundedCard()
    }

    private func readingRow(_ label: String, _ readings: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.kawaii(13, weight: .bold, language: appLanguage))
                .foregroundStyle(Palette.inkSoft)
                .frame(width: 44, alignment: .leading)
            Text(readings.joined(separator: "、"))
                .font(.kawaiiJP(16, weight: .semibold)).japaneseGlyphs()
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var strokeOrderSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(L.strokeOrder[appLanguage], accent: Palette.mint)
            StrokeOrderPlayer(paths: store.strokePaths)
                .frame(maxWidth: .infinity)
        }
        .roundedCard()
    }

    private var wordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(L.words[appLanguage], accent: Palette.lavender)
            ForEach(store.words) { word in
                HStack(spacing: 8) {
                    Button { store.send(.wordTapped(word)) } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                RubyWord(word.surface, reading: word.reading, size: 18)
                                if let meaning = wordMeaning(word, appLanguage) {
                                    Text(meaning).font(.kawaii(13, language: appLanguage))
                                        .foregroundStyle(Palette.inkSoft)
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Palette.inkSoft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    SpeakButton(word.surface)
                }
            }
        }
        .roundedCard()
    }

    private var sentencesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(L.examples[appLanguage], accent: Palette.butter)
            ForEach(store.sentences) { sentence in
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        RubyText(sentence.textJa, size: 18, highlight: store.kanji.literal)
                        if let translation = localizedTranslation(sentence.translations, appLanguage) {
                            Text(translation).font(.kawaii(14, language: appLanguage))
                                .foregroundStyle(Palette.inkSoft)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    SpeakButton(sentence.textJa)
                }
            }
        }
        .roundedCard()
    }
}
