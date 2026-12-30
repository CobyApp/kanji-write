import ComposableArchitecture
import DesignSystem
import SharedModels
import SwiftUI

public struct ReminderView: View {
    @Bindable public var store: StoreOf<ReminderFeature>
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .en
    @AppStorage(ReminderSettings.enabledKey) private var enabled = false
    @AppStorage(ReminderSettings.hoursKey) private var hoursText = ""
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showResetConfirm = false

    public init(store: StoreOf<ReminderFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    languageCard
                    reminderCard
                    resetCard
                }
                .padding(16)
                .readableWidth(sizeClass)
            }
        }
        .navigationTitle(L.settings[appLanguage])
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            L.resetProgress[appLanguage], isPresented: $showResetConfirm, titleVisibility: .visible
        ) {
            Button(L.reset[appLanguage], role: .destructive) { store.send(.resetProgress) }
            Button(L.cancel[appLanguage], role: .cancel) {}
        } message: {
            Text(L.resetProgressMessage[appLanguage])
        }
        .onChange(of: settings, initial: true) { _, new in
            store.send(.apply(enabled: new.enabled, hours: new.hours))
        }
    }

    private struct Settings: Equatable {
        let enabled: Bool
        let hours: [Int]
    }
    private var hours: [Int] { ReminderSettings.hours(hoursText) }
    private var settings: Settings { Settings(enabled: enabled, hours: hours) }

    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(L.language[appLanguage], accent: Palette.lavender)
            Picker(L.language[appLanguage], selection: $appLanguage) {
                ForEach(AppLanguage.displayOrder, id: \.self) { language in
                    Text(language.label).tag(language)
                }
            }
            .pickerStyle(.segmented)
        }
        .roundedCard()
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(L.studyReminders[appLanguage], accent: Palette.pink)
            Toggle(isOn: $enabled) {
                Text(L.studyRemindersSub[appLanguage])
                    .font(.kawaii(15, language: appLanguage)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .tint(Palette.accent)
            if enabled {
                label(L.reminderTimes[appLanguage])
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 8) {
                    ForEach(7..<24, id: \.self) { hourChip($0) }
                }
                Text((Platform.isMac ? L.reminderQuizTipMac : L.reminderQuizTip)[appLanguage])
                    .font(.kawaii(13, language: appLanguage)).foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if store.authorizationDenied {
                Text(L.notifDenied[appLanguage])
                    .font(.kawaii(14, language: appLanguage)).foregroundStyle(Palette.pinkDeep)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L.openSystemSettings[appLanguage]) {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .font(.kawaii(15, weight: .bold, language: appLanguage)).tint(Palette.accent)
                .frame(minHeight: 44)
            }
        }
        .roundedCard()
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.kawaii(14, weight: .bold, language: appLanguage)).foregroundStyle(Palette.inkSoft)
    }

    /// One hour of the day, on or off: one at least, four at most.
    private func hourChip(_ hour: Int) -> some View {
        let isOn = hours.contains(hour)
        let isFull = hours.count >= StudyReminderPlan.maxPerDay && !isOn
        return Button {
            let new = isOn ? hours.filter { $0 != hour } : hours + [hour]
            if !new.isEmpty { hoursText = ReminderSettings.text(new) }
        } label: {
            Text(String(format: "%d:00", hour))
                .font(.kawaii(15, weight: .bold)).monospacedDigit()
                .foregroundStyle(isOn ? .white : Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? Palette.accent : Palette.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.bouncy)
        .disabled(isFull).opacity(isFull ? 0.4 : 1)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var resetCard: some View {
        Button(role: .destructive) { showResetConfirm = true } label: {
            Text(L.resetProgress[appLanguage])
                .font(.kawaii(16, weight: .bold, language: appLanguage)).foregroundStyle(Palette.pinkDeep)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .roundedCard()
    }
}
