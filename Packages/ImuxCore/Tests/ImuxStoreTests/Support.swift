import Foundation
import ImuxCore
@testable import ImuxStore

/// A folder that's removed when the test ends.
final class TemporaryFolder: @unchecked Sendable {
    let url: URL

    init() {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("imux-store-tests-\(UUID().uuidString)", isDirectory: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// The shared store's folder, inside this one.
    var storeFolder: URL { url.appendingPathComponent("shared", isDirectory: true) }

    /// The app container's old folder, inside this one.
    var legacyFolder: URL { url.appendingPathComponent("legacy", isDirectory: true) }
}

/// A store the app has finished setting up, holding `log`.
func readyStore(
    in folder: TemporaryFolder,
    holding log: TimeLog = .empty(),
    onSaved: @escaping @Sendable () -> Void = {},
    hooks: StoreTestHooks = StoreTestHooks()
) throws -> SharedTimeLogStore {
    let store = try SharedTimeLogStore(folder: folder.storeFolder, role: .app, onSaved: onSaved, hooks: hooks)
    try store.withWriteLock {
        try store.replaceAll(with: log, move: nil, ready: true)
    }
    return store
}

/// A date from parts in a time zone, like `date("2026-12-20 09:30", in: "Asia/Dhaka")`.
func date(_ text: String, in zone: String = "UTC") -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: zone)
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let full = text.count == 16 ? text + ":00" : text
    return formatter.date(from: full)!
}

/// Counts calls from any thread.
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func increment() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}

struct Boom: Error {}

/// Runs `body` while nobody may look inside `folder`, the way a denied container behaves,
/// then lets them back in.
@discardableResult
func withFolderLockedOut<T>(_ folder: URL, _ body: () throws -> T) throws -> T {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: folder.path(percentEncoded: false))
    defer {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path(percentEncoded: false))
    }
    return try body()
}
