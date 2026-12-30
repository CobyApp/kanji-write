/// Small platform checks shared across features.
public enum Platform {
    /// The Mac app (Mac Catalyst).
    public static var isMac: Bool {
        #if targetEnvironment(macCatalyst)
        true
        #else
        false
        #endif
    }
}
