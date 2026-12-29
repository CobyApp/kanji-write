/// The flat, saturated colours of Home, the speed quiz, the widget and the Watch.
/// Dark ink reads on every one of them (≥ 7:1), so they carry text; the oversized
/// kanji on top is white.
public enum Pop: CaseIterable, Sendable {
    case pink, blue, yellow, mint, violet, coral

    public var hex: UInt32 {
        switch self {
        case .pink: 0xFF93BA
        case .blue: 0x8AC2FF
        case .yellow: 0xFFD94F
        case .mint: 0x78DEB5
        case .violet: 0xBDA8FF
        case .coral: 0xFFA57F
        }
    }

    public static func cycle(_ index: Int) -> Pop {
        allCases[((index % allCases.count) + allCases.count) % allCases.count]
    }
}
