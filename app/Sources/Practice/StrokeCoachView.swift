import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI
import WritingCanvas

/// The board of 획순 연습: one stroke at a time, checked as it is drawn.
struct StrokeCoachView: View {
    let store: StoreOf<PracticeFeature>
    let coach: StrokeCoach
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var line: [CGPoint] = []

    var body: some View {
        VStack(spacing: 12) {
            if let card = coach.card {
                header(card)
                steps
                GeometryReader { geo in
                    let side = max(160, min(geo.size.width, geo.size.height))
                    board(card, side: side)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Text(message)
                    .font(.kawaii(16, weight: .bold, language: appLanguage))
                    .foregroundStyle(coach.verdict == nil || coach.verdict == .right ? Palette.ink : Palette.pinkDeep)
                    .multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
                buttons
            } else {
                result
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .sensoryFeedback(trigger: coach.tries) { _, _ in
            coach.verdict == .right ? .impact(weight: .light) : .error
        }
        .sensoryFeedback(.success, trigger: coach.done)
        // Between steps it moves on alone; a finished kanji waits for a tap.
        .task(id: coach.stepIsDone && !coach.kanjiIsDone) {
            guard coach.stepIsDone, !coach.kanjiIsDone else { return }
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { store.send(.coachAdvance) }
        }
    }

    private func header(_ card: StrokeCoach.Card) -> some View {
        let item = card.item
        let readings = (item.onReadings.prefix(2) + item.kunReadings.prefix(2)).joined(separator: "・")
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(localizedGloss(item.glosses, appLanguage) ?? "")
                    .font(.kawaii(22, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                    .lineLimit(2).minimumScaleFactor(0.7)
                Text(readings)
                    .font(.kawaiiJP(15, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.inkSoft)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            Text("\(coach.done + 1) / \(coach.total)")
                .font(.kawaii(15, weight: .bold)).monospacedDigit().foregroundStyle(Palette.inkSoft)
        }
        .frame(minHeight: 56, alignment: .top)
    }

    private var steps: some View {
        HStack(spacing: 8) {
            ForEach(StrokeCoach.Step.allCases, id: \.self) { step in
                let isCurrent = step == coach.step
                Text(title(step))
                    .font(.kawaii(13, weight: .bold, language: appLanguage))
                    .foregroundStyle(isCurrent ? .white : Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(isCurrent ? Palette.ink : step.rawValue < coach.step.rawValue ? Pop.mint.color : Palette.card,
                                in: Capsule())
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
    }

    private func title(_ step: StrokeCoach.Step) -> String {
        switch step {
        case .trace: L.coachTrace[appLanguage]
        case .dots: L.coachDots[appLanguage]
        case .memory: L.coachMemory[appLanguage]
        }
    }

    private var message: String {
        if coach.stepIsDone { return !coach.kanjiIsDone ? L.coachStepDone[appLanguage] : coach.comesBack ? L.coachComesBack[appLanguage] : L.coachKanjiDone[appLanguage] }
        switch coach.verdict {
        case .backwards: return L.coachBackwards[appLanguage]
        case .tooEarly: return L.coachTooEarly[appLanguage]
        case .wrong: return coach.highlightsStroke ? L.coachFollow[appLanguage] : L.coachWrong[appLanguage]
        case .right, nil: return L.coachStroke(coach.stroke + 1, of: coach.card?.strokes.count ?? 0, appLanguage)
        }
    }

    private func board(_ card: StrokeCoach.Card, side: CGFloat) -> some View {
        let scale = side / 109
        let paths = card.strokes.map { SVGPath.path(from: SVGPath.parse($0)) }
        return Canvas { context, _ in
            var cross = Path()
            cross.move(to: CGPoint(x: side / 2, y: 0)); cross.addLine(to: CGPoint(x: side / 2, y: side))
            cross.move(to: CGPoint(x: 0, y: side / 2)); cross.addLine(to: CGPoint(x: side, y: side / 2))
            context.stroke(cross, with: .color(Palette.line), style: StrokeStyle(lineWidth: 1, dash: [6, 6]))

            var page = context
            page.scaleBy(x: scale, y: scale)
            func ink(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
            if coach.step == .trace {
                for path in paths.dropFirst(coach.stroke) { page.stroke(path, with: .color(Palette.ink.opacity(0.12)), style: ink(7)) }
            }
            for path in paths.prefix(coach.stroke) { page.stroke(path, with: .color(Palette.ink), style: ink(6)) }
            if coach.highlightsStroke, paths.indices.contains(coach.stroke) {
                page.stroke(paths[coach.stroke], with: .color(Pop.pink.color), style: ink(7))
            }
            if coach.showsStart, let start = StrokeMatcher.points(card.strokes[coach.stroke]).first {
                page.fill(Path(ellipseIn: CGRect(x: start.x - 4.5, y: start.y - 4.5, width: 9, height: 9)), with: .color(Palette.accent))
                page.draw(Text("\(coach.stroke + 1)").font(.system(size: 6.5, weight: .heavy, design: .rounded)).foregroundStyle(.white), at: start)
            }
            if let first = line.first {
                var mine = Path()
                mine.move(to: first)
                for point in line.dropFirst() { mine.addLine(to: point) }
                context.stroke(mine, with: .color(Palette.ink), style: ink(6 * scale))
            }
        }
        .frame(width: side, height: side)
        .background(Palette.card)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
            .stroke(coach.stepIsDone ? Palette.mintDeep : Palette.line, lineWidth: coach.stepIsDone ? 3 : 1.5))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { line.append($0.location) }
                .onEnded { _ in
                    let points = line.map { CGPoint(x: $0.x / scale, y: $0.y / scale) }
                    line = []
                    store.send(.coachDrew(points))
                })
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: coach.stepIsDone)
        .accessibilityLabel("\(L.coachTitle[appLanguage]), \(message)")
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            roundButton("arrow.counterclockwise", L.clear[appLanguage]) { store.send(.coachRestartStep) }
            if coach.step != .trace {
                roundButton("lightbulb.fill", L.hintShow[appLanguage]) { store.send(.coachHint) }
                    .disabled(coach.highlightsStroke || coach.stepIsDone)
                    .opacity(coach.highlightsStroke || coach.stepIsDone ? 0.4 : 1)
            }
            Button { store.send(coach.kanjiIsDone ? .coachAdvance : .coachSkip) } label: {
                Text(coach.kanjiIsDone ? L.next[appLanguage] : L.coachSkip[appLanguage])
                    .font(.kawaii(16, weight: .bold, language: appLanguage))
                    .foregroundStyle(coach.kanjiIsDone ? .white : Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(coach.kanjiIsDone ? Palette.ink : Palette.card, in: Capsule())
            }
            .buttonStyle(.bouncy)
            .continueKey()
        }
    }

    private func roundButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold)).foregroundStyle(Palette.ink)
                .frame(width: 52, height: 52)
                .background(Palette.card, in: Circle())
        }
        .buttonStyle(.bouncy)
        .accessibilityLabel(label)
    }

    private var result: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(L.coachDone[appLanguage])
                    .font(.kawaii(26, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                Text(L.coachClean(coach.clean, of: coach.total, appLanguage))
                    .font(.kawaii(17, weight: .bold, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                if !coach.helped.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L.coachHelped[appLanguage])
                            .font(.kawaii(15, weight: .bold, language: appLanguage)).foregroundStyle(Palette.ink)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                            ForEach(coach.helped) { item in
                                Text(item.answer)
                                    .font(.kawaiiJP(34, weight: .bold)).japaneseGlyphs().foregroundStyle(Palette.ink)
                                    .frame(maxWidth: .infinity, minHeight: 64)
                                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                    }
                    wideButton(L.coachAgain[appLanguage], filled: true) { store.send(.startCoach(coach.helped)) }
                }
                wideButton(L.writeNewRange[appLanguage], filled: coach.helped.isEmpty) { store.send(.exitToSetup) }
            }
            .padding(.vertical, 30)
        }
        .scrollIndicators(.hidden)
    }

    private func wideButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.kawaii(16, weight: .bold, language: appLanguage))
                .foregroundStyle(filled ? .white : Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(filled ? Palette.ink : Palette.card, in: Capsule())
        }
        .buttonStyle(.bouncy)
    }
}
