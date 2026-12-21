import Foundation
import SwiftData

/// The shared store's first schema.
///
/// Records mirror `TimeLog` one to one and keep its ids, so the rules stay in `TimeLog` and the
/// store only keeps what they produce. Never change a model here: add a `StoreSchemaV2` and a
/// migration stage in `StoreMigrationPlan` instead, so an existing store keeps its data.
enum StoreSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [ProjectRecord.self, EntryRecord.self, StoreState.self]
    }

    @Model
    final class ProjectRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        /// Where the project sits in `TimeLog.projects`.
        var position: Int

        init(id: UUID, name: String, position: Int) {
            self.id = id
            self.name = name
            self.position = position
        }
    }

    @Model
    final class EntryRecord {
        #Index<EntryRecord>([\.start])

        @Attribute(.unique) var id: UUID
        var projectID: UUID
        var start: Date
        var end: Date?
        /// Where the entry sits in `TimeLog.entries`. Entries that start at the same moment keep
        /// their order this way.
        var position: Int

        init(id: UUID, projectID: UUID, start: Date, end: Date?, position: Int) {
            self.id = id
            self.projectID = projectID
            self.start = start
            self.end = end
            self.position = position
        }
    }

    /// The one row that describes the store as a whole.
    @Model
    final class StoreState {
        /// Always `StoreState.onlyKey`, so there is never a second row.
        @Attribute(.unique) var key: String
        var currentProjectID: UUID
        /// Goes up by one with every saved change, so a reader can tell its copy is current
        /// from this row alone.
        var generation: Int
        /// False while the app is still moving the old log in. Until then the store is scratch:
        /// the app may wipe it and start again, and the widget neither reads nor writes it.
        var ready: Bool
        /// When the old `time-log.json` was moved in, and what it held. Nil for a store that
        /// started fresh.
        var movedAt: Date?
        var movedProjects: Int?
        var movedEntries: Int?
        var movedFileSize: Int?

        static let onlyKey = "state"

        init(currentProjectID: UUID, generation: Int, ready: Bool) {
            key = Self.onlyKey
            self.currentProjectID = currentProjectID
            self.generation = generation
            self.ready = ready
        }
    }
}

typealias ProjectRecord = StoreSchemaV1.ProjectRecord
typealias EntryRecord = StoreSchemaV1.EntryRecord
typealias StoreState = StoreSchemaV1.StoreState

/// How older stores reach the current schema. One version so far, so no stages yet.
enum StoreMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [StoreSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
