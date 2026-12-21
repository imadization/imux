import Foundation
import ImuxCore
import SwiftData
import Synchronization
import Testing
@testable import ImuxStore

@Suite("Shared store")
struct SharedTimeLogStoreTests {
    @Test func aFreshAppStoreIsNotReady() throws {
        let folder = TemporaryFolder()
        let store = try SharedTimeLogStore(folder: folder.storeFolder, role: .app)

        #expect(try !store.isReady)
        #expect(throws: SharedStoreError.notReady) { try store.load() }
        #expect(throws: SharedStoreError.notReady) { try store.update { _ in } }
    }

    @Test func theWidgetNeverCreatesAStore() throws {
        let folder = TemporaryFolder()

        #expect(throws: SharedStoreError.notReady) {
            try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        }
        let storeFile = folder.storeFolder.appendingPathComponent(SharedTimeLogStore.storeFileName)
        #expect(!FileManager.default.fileExists(atPath: storeFile.path(percentEncoded: false)))
    }

    @Test func theWidgetCantReadOrWriteBeforeReady() throws {
        let folder = TemporaryFolder()
        let app = try SharedTimeLogStore(folder: folder.storeFolder, role: .app)
        try app.withWriteLock { try app.replaceAll(with: .empty(), move: nil, ready: false) }

        let widget = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        #expect(throws: SharedStoreError.notReady) { try widget.load() }
        #expect(throws: SharedStoreError.notReady) {
            try widget.update { try $0.start(at: date("2026-12-20 09:00")) }
        }
    }

    @Test func updateRoundTripsEveryField() throws {
        let folder = TemporaryFolder()
        let store = try readyStore(in: folder)
        // Fractions of a second must survive exactly.
        let start = Date(timeIntervalSinceReferenceDate: 788_000_000.123456789)

        try store.update { log in
            let orbit = try log.addProject(named: "Orbit")
            try log.start(at: start)
            try log.switchProject(to: orbit.id, at: start.addingTimeInterval(1800.5))
        }

        let expected = try store.load()
        let reopened = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        #expect(try reopened.load() == expected)
        #expect(expected.projects.map(\.name) == ["General", "Orbit"])
        #expect(expected.entries.count == 2)
        #expect(expected.entries[0].start == start)
        #expect(expected.entries[0].end == start.addingTimeInterval(1800.5))
        #expect(expected.running?.projectID == expected.projects[1].id)
        #expect(expected.currentProjectID == expected.projects[1].id)
    }

    @Test func entriesThatStartTogetherKeepTheirOrder() throws {
        let folder = TemporaryFolder()
        let general = Project.general()
        let moment = date("2026-12-20 09:00")
        // After the clock moved back, a switch can leave two finished entries with one start.
        let log = TimeLog(
            projects: [general],
            entries: [
                TimeEntry(projectID: general.id, start: moment, end: moment),
                TimeEntry(projectID: general.id, start: moment, end: moment.addingTimeInterval(60)),
            ],
            currentProjectID: general.id
        )
        let store = try readyStore(in: folder, holding: log)

        #expect(try SharedTimeLogStore(folder: folder.storeFolder, role: .widget).load() == log)
        #expect(try store.load() == log)
    }

    @Test func aThrowingChangeSavesNothing() throws {
        let folder = TemporaryFolder()
        let store = try readyStore(in: folder)
        try store.update { try $0.start(at: date("2026-12-20 09:00")) }
        let before = try store.load()

        #expect(throws: TimerError.notRunning) {
            try store.update { log in
                try log.stop(at: date("2026-12-20 10:00"))
                try log.stop(at: date("2026-12-20 10:00"))
            }
        }
        let reopened = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        #expect(try reopened.load() == before)
    }

    @Test func anUnchangedUpdateIsNotSaved() throws {
        let folder = TemporaryFolder()
        let saves = Counter()
        let store = try readyStore(in: folder, onSaved: saves.increment)
        let generation = try store.generation()

        let running = try store.update { $0.running }

        #expect(running == nil)
        #expect(try store.generation() == generation)
        #expect(saves.value == 0)
    }

    @Test func aSavedChangeBumpsTheGenerationAndSignals() throws {
        let folder = TemporaryFolder()
        let saves = Counter()
        let store = try readyStore(in: folder, onSaved: saves.increment)
        let generation = try #require(try store.generation())

        try store.update { try $0.start(at: date("2026-12-20 09:00")) }

        #expect(try store.generation() == generation + 1)
        #expect(saves.value == 1)
    }

    @Test func loadSeesAnotherStoresWrite() throws {
        let folder = TemporaryFolder()
        let app = try readyStore(in: folder)
        let widget = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        #expect(try app.load().running == nil)

        let started = try widget.update { try $0.start(at: date("2026-12-20 09:00")) }

        #expect(try app.load().running == started)
    }

    @Test func twoStoresStartingTogetherRunOneEntry() async throws {
        let folder = TemporaryFolder()
        let app = try readyStore(in: folder)
        let widget = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)

        for round in 0..<10 {
            let moment = date("2026-12-20 09:00").addingTimeInterval(Double(round) * 3600)
            async let first = Result { try app.update { try $0.start(at: moment) } }
            async let second = Result { try widget.update { try $0.start(at: moment) } }
            let results = await [first, second]
            #expect(results.filter { (try? $0.get()) != nil }.count == 1)
            // The other lost the race fairly: it saw the running entry, rather than giving up.
            for case .failure(let error) in results {
                #expect(error as? TimerError == .alreadyRunning)
            }
            try app.update { try $0.stop(at: moment.addingTimeInterval(60)) }
        }
        let log = try widget.load()
        #expect(log.entries.count == 10)
        #expect(log.running == nil)
    }

    @Test func manyConcurrentUpdatesAllLand() async throws {
        let folder = TemporaryFolder()
        let app = try readyStore(in: folder)
        let widget = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)

        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<50 {
                let store = index.isMultiple(of: 2) ? app : widget
                group.addTask { try store.update { _ = try $0.addProject(named: "Project \(index)") } }
            }
            try await group.waitForAll()
        }

        #expect(try app.load().projects.count == 51)
    }

    @Test func theWriteLockGivesUpWithBusy() throws {
        let folder = TemporaryFolder()
        let store = try readyStore(in: folder)
        let other = InstanceLock(url: folder.storeFolder.appendingPathComponent(SharedTimeLogStore.lockFileName))
        #expect(try other.acquire())

        #expect(throws: SharedStoreError.busy) {
            try store.withWriteLock(waitingUpTo: .milliseconds(50)) {}
        }
        other.release()
        try store.update { try $0.start(at: date("2026-12-20 09:00")) }
    }

    @Test func aFailedSaveSavesNothing() throws {
        let folder = TemporaryFolder()
        let saves = Counter()
        let failures = Counter()
        let hooks = StoreTestHooks(beforeSave: { _ in
            if failures.value == 0 {
                failures.increment()
                throw Boom()
            }
        })
        let store = try readyStore(in: folder, onSaved: saves.increment, hooks: hooks)
        let before = try store.load()
        let generation = try store.generation()

        #expect(throws: Boom.self) { try store.update { try $0.start(at: date("2026-12-20 09:00")) } }

        #expect(try store.load() == before)
        #expect(try SharedTimeLogStore(folder: folder.storeFolder, role: .widget).load() == before)
        #expect(try store.generation() == generation)
        #expect(saves.value == 0)
        // Nothing is left half done: the next change saves normally.
        try store.update { try $0.start(at: date("2026-12-20 09:00")) }
        #expect(try store.load().running != nil)
    }

    @Test func updateWritesOnlyTheDifference() throws {
        let folder = TemporaryFolder()
        let counts = Mutex<[Int]>([])
        let hooks = StoreTestHooks(beforeSave: { context in
            counts.withLock {
                $0 = [context.insertedModelsArray.count, context.changedModelsArray.count, context.deletedModelsArray.count]
            }
        })
        let store = try readyStore(in: folder, holding: fixtureLog(), hooks: hooks)

        try store.update { try $0.stop(at: date("2026-12-21 10:00")) }

        // Nothing inserted or deleted; the stopped entry and the state (its generation) changed.
        #expect(counts.withLock { $0 } == [0, 2, 0])
    }

    @Test func aLoadNeverMixesTwoSaves() throws {
        let folder = TemporaryFolder()
        let interruptions = Counter()
        let other = Mutex<SharedTimeLogStore?>(nil)
        // Between reading the projects and reading the entries, another process adds a
        // project and starts on it.
        let hooks = StoreTestHooks(midRead: {
            guard interruptions.value == 0, let widget = other.withLock({ $0 }) else { return }
            interruptions.increment()
            try? widget.update { log in
                let project = try log.addProject(named: "Late")
                try log.start(projectID: project.id, at: date("2026-12-20 09:00"))
            }
        })
        let reader = try readyStore(in: folder, hooks: hooks)
        other.withLock { $0 = try? SharedTimeLogStore(folder: folder.storeFolder, role: .widget) }

        let log = try reader.load()

        #expect(interruptions.value == 1)
        let projectIDs = Set(log.projects.map(\.id))
        #expect(log.entries.allSatisfy { projectIDs.contains($0.projectID) })
        #expect(log == (try SharedTimeLogStore(folder: folder.storeFolder, role: .widget).load()))
    }
}
