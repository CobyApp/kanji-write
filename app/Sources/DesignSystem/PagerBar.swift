import SharedModels
import SwiftUI

/// Previous / next through the list a detail page was opened from. Quiet white
/// capsules: paging is always available, so it shouldn't outshout the content.
public struct PagerBar: View {
    private let language: AppLanguage
    private let hasPrev: Bool
    private let hasNext: Bool
    private let onStep: (Int) -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass

    public init(language: AppLanguage, hasPrev: Bool, hasNext: Bool, onStep: @escaping (Int) -> Void) {
        self.language = language
        self.hasPrev = hasPrev
        self.hasNext = hasNext
        self.onStep = onStep
    }

    public var body: some View {
        HStack(spacing: 12) {
            button(L.prev[language], enabled: hasPrev, step: -1)
            button(L.next[language], enabled: hasNext, step: 1)
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 6)
        .readableWidth(sizeClass)
        .background(Palette.background)
    }

    private func button(_ title: String, enabled: Bool, step: Int) -> some View {
        Button { onStep(step) } label: {
            HStack(spacing: 6) {
                if step < 0 { chevron("chevron.left") }
                Text(title).font(.kawaii(16, weight: .bold, language: language))
                if step > 0 { chevron("chevron.right") }
            }
            .foregroundStyle(enabled ? Palette.ink : Palette.inkSoft.opacity(0.5))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Palette.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func chevron(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 13, weight: .bold))
            .foregroundStyle(Palette.accent)
    }
}
