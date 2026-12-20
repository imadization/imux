import Foundation

/// A source of tracked time: the built-in timer, or later a service such as Toggl or Clockify.
///
/// The provider the user picks in setup is the "main clock". The app talks to it only
/// through this protocol. To add a service, write a type that conforms to it, add tests
/// with the network mocked, and register it. See CONTRIBUTING.md.
public protocol TimeProvider: Sendable {
    /// A stable id, stored in settings. Never change it after release.
    static var id: String { get }
    /// The name shown in setup and Settings.
    var displayName: String { get }

    func projects() async throws -> [Project]
    func currentProjectID() async throws -> Project.ID?
    func runningEntry() async throws -> TimeEntry?
    func entries(in interval: DateInterval) async throws -> [TimeEntry]

    @discardableResult
    func start(projectID: Project.ID?, at date: Date) async throws -> TimeEntry
    @discardableResult
    func stop(at date: Date) async throws -> TimeEntry

    /// Adds a project without making it current.
    func addProject(named name: String) async throws -> Project
    /// Makes `projectID` the current project. A running timer on another project ends at
    /// `date` and a new one starts on `projectID` at the same moment. Returns the running entry.
    @discardableResult
    func switchProject(to projectID: Project.ID, at date: Date) async throws -> TimeEntry?
}
