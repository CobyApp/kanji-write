import ComposableArchitecture
import DictionaryClient
import Foundation
import Review
import SharedModels
import WritingCanvas

/// One kanji to write, and the clues shown with it.
public struct PracticeItem: Equatable, Identifiable, Sendable {
    public let id: Int
    public let answer: String
    /// Meanings by language key.
    public let glosses: [String: String]
    public let onReadings: [String]
    public let kunReadings: [String]

    public init(id: Int, answer: String, glosses: [String: String],
                onReadings: [String] = [], kunReadings: [String] = []) {
        self.id = id
        self.answer = answer
        self.glosses = glosses
        self.onReadings = onReadings
        self.kunReadings = kunReadings
    }
}

/// The setup choices worth surviving the session being closed. Someone working
/// through 1級 a stretch at a time should not have to re-pick the level and
/// re-drag the range every time.
public struct PracticeSettings: Equatable, Codable, Sendable {
    public var level: String
    public var start: Int
    public var end: Int
}

/// 획순 연습: pick a level and a range, then write each kanji stroke by stroke with
/// every stroke checked as it is drawn (see `StrokeCoach`).
@Reducer
public struct PracticeFeature {
    @ObservableState
    public struct State: Equatable {
        public enum Phase: Equatable { case setup, coaching }
        public var phase: Phase = .setup
        /// The running round.
        public var coach: StrokeCoach?

        /// All kanji + glosses (loaded on appear).
        public var kanji: IdentifiedArrayOf<Kanji> = []
        public var glossesByID: [Int: [String: String]] = [:]

        /// Chosen level + inclusive 0-based range within `levelItems`.
        public var level = "10級"
        public var start = 0
        public var end = 19

        public init() {}

        /// Keep the range inside the level. Does nothing before the kanji have
        /// loaded: clamping against an empty list would collapse it to one.
        mutating func clampRange() {
            guard levelCount > 0 else { return }
            start = min(max(0, start), levelCount - 1)
            end = min(max(end, start), levelCount - 1)
        }

        /// The level's kanji in study order that have stroke data to check against.
        public var levelItems: [PracticeItem] {
            studyOrder(kanji.elements, exam: ExamType.current, level: ExamLevel(rawValue: level))
                .filter(\.hasVerifiedStrokeOrder)
                .map {
                    PracticeItem(id: $0.id, answer: $0.literal, glosses: glossesByID[$0.id] ?? [:],
                                 onReadings: $0.onReadings, kunReadings: $0.kunReadingsForDisplay)
                }
        }
        public var levelCount: Int { levelItems.count }
        /// How many kanji the chosen range covers.
        public var count: Int { max(0, min(end, levelCount - 1) - start + 1) }
    }

    public enum Action: Equatable {
        case onAppear
        case loaded([Kanji], [Int: [String: String]])
        case restored(PracticeSettings)
        case levelSelected(String)
        case setStart(Double)
        case setEnd(Double)
        case startTapped
        case startCoach([PracticeItem])
        case coachLoaded([StrokeCoach.Card])
        case coachDrew([CGPoint])
        case coachAdvance        // next step or next kanji
        case coachSkip
        case coachHint
        case coachRestartStep
        case exitToSetup         // closing a run goes back to the range picker
    }

    @Dependency(\.dictionaryClient) var dictionaryClient

    private enum CancelID { case coach }

    static let settingsKey = "practiceSettings"

    /// Remember the setup for next time. UserDefaults is the right home: it is
    /// a UI preference, not study data, and losing it costs nothing.
    private func persist(_ state: State) -> Effect<Action> {
        let settings = PracticeSettings(level: state.level, start: state.start, end: state.end)
        return .run { _ in
            if let data = try? JSONEncoder().encode(settings) {
                UserDefaults.standard.set(data, forKey: Self.settingsKey)
            }
        }
    }

    private func restoreSettings() -> Effect<Action> {
        .run { send in
            guard let data = UserDefaults.standard.data(forKey: Self.settingsKey),
                  let settings = try? JSONDecoder().decode(PracticeSettings.self, from: data)
            else { return }
            await send(.restored(settings))
        }
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.kanji.isEmpty else { return .none }
                return .merge(
                    .run { send in
                        let all = (try? await dictionaryClient.allKanji()) ?? []
                        let glosses = (try? await dictionaryClient.allGlosses()) ?? [:]
                        await send(.loaded(all, glosses))
                    },
                    restoreSettings())

            case let .restored(settings):
                // The other exam's level may be the one remembered.
                guard ExamType.current.levels.contains(where: { $0.rawValue == settings.level }) else { return .none }
                state.level = settings.level
                state.start = settings.start
                state.end = settings.end
                state.clampRange()
                return .none

            case let .loaded(all, glosses):
                state.kanji = IdentifiedArray(uniqueElements: all)
                state.glossesByID = glosses
                if !ExamType.current.levels.contains(where: { $0.rawValue == state.level }) {
                    state.level = ExamType.current.defaultLevel.rawValue
                }
                state.clampRange()
                return .none

            case let .levelSelected(level):
                state.level = level
                state.start = 0          // a new level's range starts at the top
                state.end = 19
                state.clampRange()
                return persist(state)

            case let .setStart(value):
                state.start = Int(value.rounded())
                state.end = max(state.end, state.start)
                state.clampRange()
                return persist(state)

            case let .setEnd(value):
                state.end = Int(value.rounded())
                // Dragging the end below the start would invert the range.
                state.start = min(state.start, state.end)
                state.clampRange()
                return persist(state)

            case .startTapped:
                state.clampRange()
                let items = state.levelItems
                guard !items.isEmpty else { return .none }
                return .send(.startCoach(Array(items[state.start...state.end])))

            case let .startCoach(items):
                return .run { send in
                    var cards: [StrokeCoach.Card] = []
                    for item in items {
                        cards.append(.init(item: item, strokes: (try? await dictionaryClient.strokeOrder(item.id)) ?? []))
                    }
                    await send(.coachLoaded(cards))
                }
                .cancellable(id: CancelID.coach, cancelInFlight: true)

            case let .coachLoaded(cards):
                let coach = StrokeCoach(cards)
                guard !coach.isFinished else { return .none }
                state.coach = coach
                state.phase = .coaching
                return .none

            case let .coachDrew(points):
                state.coach?.draw(points)
                return .none
            case .coachAdvance:
                state.coach?.advance()
                return .none
            case .coachSkip:
                state.coach?.skip()
                return .none
            case .coachHint:
                state.coach?.showStroke()
                return .none
            case .coachRestartStep:
                state.coach?.restartStep()
                return .none

            case .exitToSetup:
                state.phase = .setup
                state.coach = nil
                return .cancel(id: CancelID.coach)
            }
        }
    }
}
