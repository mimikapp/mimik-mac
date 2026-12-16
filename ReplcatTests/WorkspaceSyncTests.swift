import CoreData
import Foundation
import XCTest
@testable import Replcat

final class WorkspaceSyncTests: XCTestCase {
  private let id = UUID(), keyID = UUID(), retiredID = UUID(), valueID = UUID()
  private let date = Date(timeIntervalSince1970: 1000)
  private let author = GitUserIdentity(name: "Sync test", email: "sync@example.invalid")

  private func snapshot(_ text: String, retired: Bool, timestamp: Date? = nil) -> WorkspaceSnapshotFile {
    let updated = timestamp ?? date
    func key(_ id: UUID, _ name: String) -> WorkspaceTranslationKeyExportRecord {
      .init(id: id, key: name, author: "", groupId: nil, excludedAppIds: [], createdAt: date, updatedAt: updated)
    }
    return .init(schemaVersion: 2, format: "replcat.workspace", exportedAt: updated,
      workspace: .init(id: id, name: "Shop", description: "", defaultLanguageCode: "", createdAt: date, updatedAt: updated, lastAccessed: updated),
      languages: [], apps: [], translationGroups: [],
      translationKeys: [key(keyID, "Pay")] + (retired ? [key(retiredID, "Retired")] : []),
      translationValues: [.init(id: valueID, keyId: keyID, languageCode: "fr", value: text, approved: false,
                                approvedBy: "", translatedBy: "", appId: nil, createdAt: date, updatedAt: updated)])
  }

  func testRetryAlreadyStagedSnapshotAfterCommitFailure() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try GitCommandRunner.initRepository(at: root)

    // Exercise both an initial commit and an update to an existing snapshot.
    for text in ["Pay", "Payer"] {
      let plan = try WorkspaceRepositorySnapshotIO.plan(for: snapshot(text, retired: false))
      try WorkspaceRepositorySnapshotIO.stageForCommit(plan: plan, at: root)
      let lock = root.appendingPathComponent(".git/index.lock")
      try Data().write(to: lock)
      XCTAssertThrowsError(try GitCommandRunner.commit(at: root, message: "Save", author: author))
      try FileManager.default.removeItem(at: lock)

      try WorkspaceRepositorySnapshotIO.stageForCommit(plan: plan, at: root)
      try GitCommandRunner.commit(at: root, message: "Retry", author: author)
      let saved = try WorkspaceRepositorySnapshotIO.loadSnapshot(fromRepositoryRoot: root, gitRevision: "HEAD")
      XCTAssertEqual(saved.translationValues.first?.value, text)
      XCTAssertThrowsError(try WorkspaceRepositorySnapshotIO.stageForCommit(plan: plan, at: root)) {
        guard case GitCommandError.nothingToCommit = $0 else { return XCTFail("Unexpected error: \($0)") }
      }
    }
    XCTAssertEqual(try GitCommandRunner.run(in: root, arguments: ["rev-list", "--count", "HEAD"]), "2")
  }

  func testIncomingDeletionAndIndependentLocalTranslation() throws {
    let result = try WorkspaceSnapshotMerger.merge(base: snapshot("Pay", retired: true),
      local: snapshot("Payer", retired: true), remote: snapshot("Pay", retired: false))
    XCTAssertEqual(result.snapshot.translationKeys.map(\.id), [keyID])
    XCTAssertEqual(result.snapshot.translationValues.first?.value, "Payer")
    XCTAssertEqual(result.summary.incoming.map(\.title), ["Retired"])
    XCTAssertEqual(result.summary.incoming.first?.action, .deleted)
    XCTAssertEqual(result.summary.kept.map(\.title), ["Pay · fr · Shared"])
  }

  func testDeletingKeyWithLocallyEditedValueConflicts() {
    let local = snapshot("Payer", retired: false)
    let remote = WorkspaceSnapshotFile(schemaVersion: 2, format: local.format, exportedAt: date,
      workspace: local.workspace, languages: [], apps: [], translationGroups: [], translationKeys: [], translationValues: [])
    XCTAssertThrowsError(try WorkspaceSnapshotMerger.merge(base: snapshot("Pay", retired: false), local: local, remote: remote)) {
      XCTAssertTrue($0.localizedDescription.contains("Pay · fr · Shared"))
    }
  }

  func testIdenticalEditsAndDifferentTimestampsAreQuiet() throws {
    let result = try WorkspaceSnapshotMerger.merge(base: snapshot("Pay", retired: false),
      local: snapshot("Payer", retired: false), remote: snapshot("Payer", retired: false, timestamp: Date()))
    XCTAssertTrue(result.summary.incoming.isEmpty)
    XCTAssertTrue(result.summary.kept.isEmpty)
  }

  func testTranslationConflictNamesTheItem() {
    XCTAssertThrowsError(try WorkspaceSnapshotMerger.merge(base: snapshot("Pay", retired: true),
      local: snapshot("Payer", retired: true), remote: snapshot("Régler", retired: true))) {
      XCTAssertTrue($0.localizedDescription.contains("Pay · fr · Shared"))
    }
  }

  func testSyncUsecaseAppliesRemoteDeletionToCoreDataAndRepeatsWithoutCommit() async throws {
    let container = NSPersistentContainer(name: "AppModels")
    let store = NSPersistentStoreDescription()
    store.type = NSInMemoryStoreType
    container.persistentStoreDescriptions = [store]
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
      container.loadPersistentStores { _, error in
        if let error { continuation.resume(throwing: error) } else { continuation.resume() }
      }
    }
    let context = container.newBackgroundContext()
    let snapshots = WorkspaceSnapshotRepositoryImpl(localSource: .init(context: context))
    let export = ExportWorkspaceUsecase(snapshots: snapshots)
    let workspaces = WorkspaceRepositoryImpl(localSource: .init(context: context), langRepo: .init(dataSource: LangDataSource()))
    let usecase = WorkspaceVcsUsecase(workspaceRepository: workspaces, exportUsecase: export, snapshotRepository: snapshots)
    let ws = try await snapshots.importSnapshot(snapshot("Pay", retired: true), resolvedName: "Shop")
    let original = try await export.exportForRepository(workspaceId: ws.id)
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let team = temp.appendingPathComponent("team"), local = temp.appendingPathComponent("local")
    try FileManager.default.createDirectory(at: team, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temp) }
    try GitCommandRunner.run(in: team, arguments: ["init", "-b", "main"])
    _ = try WorkspaceRepositorySnapshotIO.writeSplitSnapshot(original, to: team)
    try GitCommandRunner.stageAll(at: team)
    try GitCommandRunner.commit(at: team, message: "Initial", author: author)
    try GitCommandRunner.run(in: temp, arguments: ["clone", team.path, local.path])
    let workspace = try await workspaces.setVcsRootPath(id: ws.id, path: local.path)
    let configured = try XCTUnwrap(workspace)
    let removed = try XCTUnwrap(original.translationKeys.first { $0.key == "Retired" })
    let keyFile = team.appendingPathComponent("replcat/keys/\(removed.id.uuidString).json")
    try FileManager.default.removeItem(at: keyFile)
    try GitCommandRunner.stageAll(at: team)
    try GitCommandRunner.commit(at: team, message: "Remove retired key", author: author)
    let (_, first) = try await usecase.syncFromRemote(for: configured)
    XCTAssertEqual(first.incoming.map(\.title), ["Retired"])
    let applied = try await export.exportForRepository(workspaceId: ws.id)
    XCTAssertEqual(applied.translationKeys.map(\.key), ["Pay"])
    let (_, second) = try await usecase.syncFromRemote(for: configured)
    XCTAssertTrue(second.incoming.isEmpty)
    XCTAssertEqual(try GitCommandRunner.run(in: local, arguments: ["rev-parse", "HEAD"]), first.revision)
  }

  func testDivergentRepositoriesRetainHistoryAndRepeatSyncIsQuiet() throws {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let team = temp.appendingPathComponent("team"), local = temp.appendingPathComponent("local")
    try FileManager.default.createDirectory(at: team, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temp) }
    func commit(_ value: WorkspaceSnapshotFile, at root: URL) throws {
      _ = try WorkspaceRepositorySnapshotIO.writeSplitSnapshot(value, to: root)
      try GitCommandRunner.stageAll(at: root)
      try GitCommandRunner.commit(at: root, message: "Fixture update", author: author)
    }
    try GitCommandRunner.run(in: team, arguments: ["init", "-b", "main"])
    try commit(snapshot("Pay", retired: true), at: team)
    try GitCommandRunner.run(in: temp, arguments: ["clone", team.path, local.path])
    try commit(snapshot("Pay", retired: false), at: team)
    try commit(snapshot("Payer", retired: true), at: local)

    let session = try WorkspaceGitSync(root: local)
    func read(_ revision: String) throws -> WorkspaceSnapshotFile {
      try WorkspaceRepositorySnapshotIO.loadSnapshot(fromRepositoryRoot: local, gitRevision: revision)
    }
    let result = try WorkspaceSnapshotMerger.merge(base: read(session.base), local: read(session.head), remote: read(session.remote))
    let prepared = try session.prepare(snapshot: result.snapshot, matchesRemote: false, matchesHead: false) { author }
    // Another team commit after fetch must wait for the next sync.
    try commit(snapshot("Régler", retired: false), at: team)
    try session.advance(to: prepared)
    let parents = try GitCommandRunner.run(in: local, arguments: ["show", "-s", "--format=%P", "HEAD"])
    XCTAssertEqual(Set(parents.split(separator: " ").map(String.init)), [session.head, session.remote])
    let saved = try read("HEAD")
    XCTAssertEqual(saved.translationKeys.map(\.id), [keyID])
    XCTAssertEqual(saved.translationValues.first?.value, "Payer")
    let repeated = try WorkspaceSnapshotMerger.merge(base: read(session.remote), local: saved, remote: read(session.remote))
    XCTAssertTrue(repeated.summary.incoming.isEmpty)
    let next = try WorkspaceGitSync(root: local)
    XCTAssertThrowsError(try WorkspaceSnapshotMerger.merge(base: read(next.base), local: saved, remote: read(next.remote)))
    XCTAssertEqual(try GitCommandRunner.run(in: local, arguments: ["rev-parse", "HEAD"]), prepared)

    try "local file".write(to: local.appendingPathComponent("notes"), atomically: true, encoding: .utf8)
    XCTAssertThrowsError(try WorkspaceGitSync(root: local))
  }
}
