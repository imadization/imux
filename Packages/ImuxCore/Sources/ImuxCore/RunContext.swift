/// Where this copy of imux is running.
///
/// Xcode previews may start the app itself. A preview must never open the real store, move
/// the time log, take a lock or register the shortcut, so the app asks this first.
public enum RunContext {
    /// True inside an Xcode preview, judged from the process environment.
    public static func isPreview(_ environment: [String: String]) -> Bool {
        environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}
