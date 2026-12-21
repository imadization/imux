import Foundation
import ImuxCore

/// Where the shared store and its locks live.
///
/// The App Group id comes from the build: `Config/App.xcconfig` sets `IMUX_APP_GROUP` to the
/// signing team's prefix plus `app.imux`, and the Info.plist key `IMUXAppGroup` carries it to
/// the code, so the id is written down once.
public enum StoreLocation {
    public static let groupInfoKey = "IMUXAppGroup"
    public static let instanceLockName = "imux.lock"

    /// The App Group this build belongs to, or nil when the build didn't set one.
    public static func groupIdentifier(in bundle: Bundle = .main) -> String? {
        groupIdentifier(infoValue: bundle.object(forInfoDictionaryKey: groupInfoKey))
    }

    static func groupIdentifier(infoValue: Any?) -> String? {
        guard let identifier = infoValue as? String, !identifier.isEmpty, !identifier.contains("$(") else {
            return nil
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
        case .storeMissing: return "imux can't find its store. Your time log's backup is time-log-v1-backup.json."
        case .moveFailed: return "imux couldn't move your time log into its new store. The file is untouched."
        case .folderUnavailable: return "imux can't open its shared folder. Your time log is untouched."
        }
    }
}
