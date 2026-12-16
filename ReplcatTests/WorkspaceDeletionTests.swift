import CoreData
import XCTest
@testable import Replcat

final class WorkspaceDeletionTests: XCTestCase {
  func testDeletionIsAtomicAndScopedToOneWorkspace() async throws {
    let container = NSPersistentContainer(name: "AppModels")
    try container.persistentStoreCoordinator.addPersistentStore(
      ofType: NSInMemoryStoreType, configurationName: nil, at: nil)
    let context = container.newBackgroundContext()
    let snapshots = WorkspaceSnapshotLocalDataSource(context: context)
    let workspaces = WorkspaceLocalDataSource(context: context)
    let date = Date(), group = UUID(), key = UUID(), app = UUID()
    let snapshot = WorkspaceSnapshotFile(schemaVersion: 2, format: "replcat.workspace", exportedAt: date,
      workspace: .init(id: UUID(), name: "Shop", description: "", defaultLanguageCode: "fr",
                       createdAt: date, updatedAt: date, lastAccessed: date),
      languages: [.init(id: UUID(), code: "fr", active: true, author: "", createdAt: date, updatedAt: date)],
      apps: [.init(id: app, name: "Shop", description: "", platformId: "ios", createdAt: date, updatedAt: date, lastAccessed: date)],
      translationGroups: [.init(id: group, key: "root", parentGroupId: nil, createdAt: date, updatedAt: date)],
      translationKeys: [.init(id: key, key: "Pay", author: "", groupId: group, excludedAppIds: [], createdAt: date, updatedAt: date)],
      translationValues: [nil, app].map { override in
        .init(id: UUID(), keyId: key, languageCode: "fr", value: "Payer", approved: false,
              approvedBy: "", translatedBy: "", appId: override, createdAt: date, updatedAt: date)
      })
    let target = try await snapshots.importSnapshot(snapshot, resolvedName: "Remove")
    let survivor = try await snapshots.importSnapshot(snapshot, resolvedName: "Keep")
    let before = try await snapshots.export(workspaceId: survivor.id)

    // An invalid pending insert prevents saving. The deletion must be retryable.
    let invalidID = try await context.perform {
      let invalid = AppEntity(context: context)
      try context.obtainPermanentIDs(for: [invalid])
      return invalid.objectID
    }
    do {
      try await workspaces.delete(id: target.id)
      XCTFail("Expected validation to prevent the save")
    } catch {
      let restored = try await snapshots.export(workspaceId: target.id)
      XCTAssertEqual(restored.translationValues.count, 2)
    }
    try await context.perform {
      let invalid = try context.existingObject(with: invalidID)
      XCTAssertTrue(invalid.isInserted)
      context.delete(invalid)
    }

    try await workspaces.delete(id: target.id)
    try await workspaces.delete(id: target.id)
    let reader = container.newBackgroundContext()
    let after = try await WorkspaceSnapshotLocalDataSource(context: reader).export(workspaceId: survivor.id)
    XCTAssertTrue(before.equalsIgnoringExportTimestamp(after))
    try await reader.perform {
      for name in ["WorkspaceEntity", "WorkspaceLangEntity", "AppEntity", "TranslationGroupEntity", "TranslationKeyEntity", "TranslationValueEntity"] {
        let count = try reader.count(for: NSFetchRequest<NSFetchRequestResult>(entityName: name))
        XCTAssertEqual(count, name == "TranslationValueEntity" ? 2 : 1, name)
      }
    }
  }
}
