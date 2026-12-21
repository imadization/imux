import Foundation
import ImuxCore

/// Where the shared store and its locks live.
///
/// The App Group id comes from the build: `Config/App.xcconfig` sets `IMUX_APP_GROUP` to the
/// signing team's prefix plus the app's bundle id, and the Info.plist key `IMUXAppGroup`
/// carries it to the code, so the id is written down once. A copy with another bundle id, such
/// as a test build, gets a group, and a time log, of its own.
public enum StoreLocation {
    public static let groupInfoKey = "IMUXAppGroup"
    public static let instanceLockName = "imux.lock"

    /// The App Group this build belongs to.
    ///
    /// Throws `folderUnavailable` when the build set none, and `noSigningTeam` when it has no
    /// team prefix (a build without a team). A store made in that group would sit where no
    /// signed build ever looks, so imux refuses rather than strand the time log there.
    public static func groupIdentifier(in bundle: Bundle = .main) throws -> String {
        try groupIdentifier(infoValue: bundle.object(forInfoDictionaryKey: groupInfoKey))
    }

    static func groupIdentifier(infoValue: Any?) throws -> String {
        guard let identifier = infoValue as? String, !identifier.isEmpty, !identifier.contains("$(") else {
            throw SharedStoreError.folderUnavailable
        }
        // A team id is ten capital letters and digits.
        guard identifier.firstMatch(of: /^[A-Z0-9]{10}\./) != nil else {
            throw SharedStoreError.noSigningTeam
        }
        return identifier
    }

    /// `Library/Application Support/imux` in the group's container, created if needed.
    /// Throws `folderUnavailable` when macOS won't give imux the group's folder.
    public static func sharedFolder(groupIdentifier: String, fileManager: FileManager = .default) throws -> URL {
        // On macOS this returns a URL even for a group imux doesn't belong to, so creating the
        // folder is the real test.
        guard let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier) else {
            throw SharedStoreError.folderUnavailable
        }
        let folder = sharedFolder(inContainer: container)
        do {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw SharedStoreError.folderUnavailable
        }
        return folder
    }

    static func sharedFolder(inContainer container: URL) -> URL {
        container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("imux", isDirectory: true)
    }

    /// The folder in the app's own container that held `time-log.json` before the move.
    public static func legacyFolder() throws -> URL {
        try FileTimeLogStore.defaultURL().deletingLastPathComponent()
    }

    /// The lock that keeps imux to one running copy, next to the shared store.
    public static func instanceLockURL(inSharedFolder folder: URL) -> URL {
        folder.appendingPathComponent(instanceLockName, isDirectory: false)
    }
}

/// What the panel or the widget says when the store can't do something.
public enum StoreMessages {
    public static func message(for error: any Error) -> String {
        guard let error = error as? SharedStoreError else {
            return TimerService.message(for: error)
        }
        switch error {
        case .notReady: return "Open imux to finish setting up."
        case .busy: return "imux couldn't save that change. Your time log is unchanged."
        case .storeMissing: return "imux can't find its store. Your time log is safe in a backup file, time-log-v1-backup, next to time-log.json."
        case .moveFailed: return "imux couldn't move your time log into its new store. The file is untouched."
        case .folderUnavailable: return "imux can't open its shared folder. Your time log is untouched."
        case .noSigningTeam:
            return "This build of imux has no signing team, so it can't open its shared folder. Set DEVELOPMENT_TEAM in Config/Local.xcconfig."
        case .otherCopyRunning:
            return "Another copy of imux is running. Quit it, then open imux again. Your time log is untouched."
        }
    }

    /// What the panel says when imux couldn't open the time log at launch.
    public static func launchMessage(for error: any Error) -> String {
        if error is SharedStoreError || error is TimeLogStoreError {
            return message(for: error)
        }
        return "imux couldn't open your time log. Nothing was changed."
    }
}
