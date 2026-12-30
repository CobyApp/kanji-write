import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI

/// The kanji's meaning for the selected language, falling back deterministically.
func localizedGloss(_ glosses: [String: String], _ language: AppLanguage) -> String? {
    for key in [language.glossKey, "en", "ja", "ko", "zh"] {
        if let value = glosses[key], !value.isEmpty { return value }
    }
    return glosses.values.first(where: { !$0.isEmpty })
}

/// 획순 연습: a level and a range, then the stroke-by-stroke board.
public struct PracticeView: View {
    @Bindable public var store: StoreOf<PracticeFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage("examType") private var examType: ExamType = .kanken
    @Environment(\.horizontalSizeClass) private var sizeClass

    public init(store: StoreOf<PracticeFeature>) { self.store = store }

    public var body: some View {
        ZStack {
            AuroraBackground()
            Group {
                if store.phase == .coaching, let coach = store.coach {
                    StrokeCoachView(store: store, coach: coach)
                } else {
                    setupView
                }
            }
            .readableWidth(sizeClass)
        }
        .task { store.send(.onAppear) }
    }

    private var rangeLow: Binding<Int> {
        Binding(get: { store.start }, set: { store.send(.setStart(Double($0))) })
    }
    private var rangeHigh: Binding<Int> {
        Binding(get: { store.end }, set: { store.send(.setEnd(Double($0))) })
    }

    private var setupView: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text(L.coachTitle[appLanguage])
                        .font(.kawaii(24, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    Text(L.coachSub[appLanguage])
                        .font(.kawaii(14, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                }
                .padding(.top, 8)
                settingCard(L.targetLevel[appLanguage]) {
                    // Chips wrap onto as many rows as needed: 漢検 has ten 級.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 8)], spacing: 8) {
                        ForEach(examType.levels.map(\.rawValue), id: \.self) { levelChip($0) }
                    }
                }
                settingCard(L.writeRange[appLanguage]) {
                    VStack(spacing: 4) {
                        RangeSlider(low: rangeLow, high: rangeHigh, in: 0...max(1, store.levelCount - 1),
                                    accent: Palette.accent)
                        Text("\(store.start + 1) ~ \(min(store.end + 1, max(1, store.levelCount))) · \(store.count)\(L.unitCount[appLanguage])")
                            .font(.kawaii(15, weight: .bold)).foregroundStyle(Palette.accent)
                    }
                }
            }
            .padding(20)
        }
        // Always in reach, however small the screen.
        .safeAreaInset(edge: .bottom) {
            Button { store.send(.startTapped) } label: {
                Text(L.coachStart[appLanguage])
                    .font(.kawaii(17, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(Palette.ink).clipShape(Capsule())
            }
            .buttonStyle(.bouncy)
            .continueKey()
            .disabled(store.count == 0).opacity(store.count == 0 ? 0.4 : 1)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(Palette.background)
        }
    }

    private func levelChip(_ level: String) -> some View {
        let selected = store.level == level
        return Button { store.send(.levelSelected(level)) } label: {
            Text(level)
                .font(.kawaii(14, weight: .bold))
                .foregroundStyle(selected ? .white : Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .background(selected ? Palette.accent : Palette.background)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(
                    selected ? .clear : Palette.ink.opacity(0.10), lineWidth: 1))
        }
        .buttonStyle(.bouncy)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func settingCard<C: View>(_ title: String, @ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.kawaii(14, weight: .bold, language: appLanguage)).foregroundStyle(Palette.inkSoft)
            inner()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .roundedCard()
    }
}
