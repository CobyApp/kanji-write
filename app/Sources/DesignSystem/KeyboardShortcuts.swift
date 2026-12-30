import SwiftUI

/// Keys for a Mac, or an iPad with a keyboard.
extension View {
    /// The first answer is 1, the second 2, and so on.
    public func answerKey(_ index: Int) -> some View {
        keyboardShortcut((0..<9).contains(index)
            ? KeyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: []) : nil)
    }

    /// Return goes on: the one main button of a screen.
    public func continueKey() -> some View { keyboardShortcut(.defaultAction) }
}
