import ComposableArchitecture
import Foundation
import Review

@Reducer
public struct ReminderFeature {
    @ObservableState
    public struct State: Equatable {
        public var authorizationDenied = false
        public init() {}
    }

    public enum Action: Equatable {
        case apply(enabled: Bool, hours: [Int])
        case authorizationResult(Bool)
        case resetProgress   // clears kanji + word SRS records, quiz SRS, wordbook
    }

    @Dependency(\.notificationClient) var notificationClient
    @Dependency(\.reviewStore) var reviewStore
    @Dependency(\.wordReviewStore) var wordReviewStore
    @Dependency(\.quizStore) var quizStore

    private enum CancelID { case apply }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .resetProgress:
                return .run { _ in
                    await reviewStore.saveRecords([])
                    await wordReviewStore.saveRecords([])
                    await quizStore.save([])   // reset quiz spaced-repetition too
                    // Bookmarks are a collection, not progress, and stay.
                    UserDefaults.standard.set(0, forKey: "studyStartIndex")
                }
            case let .apply(enabled, hours):
                guard enabled else {
                    state.authorizationDenied = false
                    return .run { _ in await notificationClient.cancelReminders() }
                }
                return .run { send in
                    let granted = await notificationClient.requestAuthorization()
                    if granted {
                        await notificationClient.schedule(hours)
                    }
                    await send(.authorizationResult(granted))
                }
                .cancellable(id: CancelID.apply, cancelInFlight: true)
            case let .authorizationResult(granted):
                state.authorizationDenied = !granted
                return .none
            }
        }
    }
}
