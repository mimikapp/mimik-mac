import XCTest
@testable import Replcat

final class TranslationPersistenceTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var repository: WSTranslationRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    let context = stack.makeContext()
    repository = WSTranslationRepoImpl(
      localKeySource: WSTranslationKeyLocalDataSource(context: context),
      localGroupSource: WSTranslationGroupLocalDataSource(context: context),
      localValueSource: WSTranslationValueLocalDataSource(context: context)
    )
  }

  override func tearDown() {
    repository = nil
    stack = nil
  }

  func testCreatesRootAndNestedGroupsInOrder() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let checkout = try await repository.addGroup(workspaceId: workspace, name: "checkout", parentId: root.id)
    let payment = try await repository.addGroup(workspaceId: workspace, name: "payment", parentId: checkout.id)

    XCTAssertEqual(payment.parentGroupId, checkout.id)
    let roots = try await repository.fetchRootGroupsByWorkspaceId(workspaceId: workspace)
    XCTAssertEqual(roots.map(\.id), [root.id])
    let children = try await repository.fetchGroupsByParent(parentId: checkout.id)
    XCTAssertEqual(children.map(\.id), [payment.id])
  }

  func testRejectsDuplicateGroupNamesWithinParentButAllowsThemElsewhere() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let otherRoot = try await repository.addGroup(workspaceId: workspace, name: "other", parentId: nil)
    _ = try await repository.addGroup(workspaceId: workspace, name: "shared", parentId: root.id)
    _ = try await repository.addGroup(workspaceId: workspace, name: "shared", parentId: otherRoot.id)

    do {
      _ = try await repository.addGroup(workspaceId: workspace, name: "shared", parentId: root.id)
      XCTFail("Expected duplicate group error")
    } catch let error as ValidationError {
      guard case .AlreadyExists = error else { XCTFail("Unexpected validation error"); return }
    }
  }

  func testCreatesAndFindsKeysByGroupAndWorkspace() async throws {
    let workspace = UUID()
    let otherWorkspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let otherRoot = try await repository.addDefGroup(workspaceId: otherWorkspace)
    let key = try await repository.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])
    _ = try await repository.addTranslation(key: "title", groupId: otherRoot.id, workspaceId: otherWorkspace, excludedApps: [])

    let groupKeys = try await repository.fetchKeysByGroupId(groupId: root.id)
    let workspaceKeys = try await repository.fetchKeysByWorkspaceId(workspaceId: workspace)
    let missingKeys = try await repository.fetchKeysByWorkspaceId(workspaceId: UUID())
    XCTAssertEqual(groupKeys.map(\.id), [key.id])
    XCTAssertEqual(workspaceKeys.map(\.id), [key.id])
    XCTAssertTrue(missingKeys.isEmpty)
  }

  func testRejectsDuplicateAndEmptyKeys() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    _ = try await repository.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])

    do {
      _ = try await repository.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])
      XCTFail("Expected duplicate key error")
    } catch let error as ValidationError {
      guard case .AlreadyExists = error else { XCTFail("Unexpected validation error"); return }
    }
    do {
      _ = try await repository.addTranslation(key: "  ", groupId: root.id, workspaceId: workspace, excludedApps: [])
      XCTFail("Expected empty key error")
    } catch let error as ValidationError {
      guard case .EmptyKey = error else { XCTFail("Unexpected validation error"); return }
    }
  }

  func testUpsertMaintainsOneSharedValueAndOneAppOverride() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let key = try await repository.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])
    let appID = UUID()
    let shared = try await repository.upsertValue(keyId: key.id, lang: "fr", value: "Titre", translatedBy: "test", appId: nil)
    let override = try await repository.upsertValue(keyId: key.id, lang: "fr", value: "Title", translatedBy: "test", appId: appID)
    _ = try await repository.upsertValue(keyId: key.id, lang: "fr", value: "Titre modifié", translatedBy: "test", appId: nil)

    let values = try await repository.fetchValues(forKeyIds: [key.id])
    XCTAssertEqual(values.count, 2)
    XCTAssertEqual(values.first(where: { $0.id == shared.id })?.value, "Titre modifié")
    XCTAssertEqual(values.first(where: { $0.id == override.id })?.value, "Title")
    XCTAssertEqual(values.first(where: { $0.id == override.id })?.appId, appID)
  }

  func testUpdatesExcludedAppsAndRenamesWithoutAllowingConflicts() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let first = try await repository.addGroup(workspaceId: workspace, name: "first", parentId: root.id)
    let second = try await repository.addGroup(workspaceId: workspace, name: "second", parentId: root.id)
    let key = try await repository.addTranslation(key: "title", groupId: first.id, workspaceId: workspace, excludedApps: [])
    let appID = UUID()

    let updatedKey = try await repository.updateExcludedApps(keyId: key.id, excludedApps: [appID])
    let renamed = try await repository.renameGroup(id: first.id, workspaceId: workspace, parentGroupId: root.id, name: "renamed")
    XCTAssertEqual(updatedKey.excludedApps, [appID])
    XCTAssertEqual(renamed.key, "renamed")

    do {
      _ = try await repository.renameGroup(id: second.id, workspaceId: workspace, parentGroupId: root.id, name: "renamed")
      XCTFail("Expected rename conflict")
    } catch let error as ValidationError {
      guard case .AlreadyExists = error else { XCTFail("Unexpected validation error"); return }
    }
  }

  func testDeletingSubtreeRemovesDescendantsKeysAndValuesButKeepsSibling() async throws {
    let workspace = UUID()
    let root = try await repository.addDefGroup(workspaceId: workspace)
    let removed = try await repository.addGroup(workspaceId: workspace, name: "removed", parentId: root.id)
    let descendant = try await repository.addGroup(workspaceId: workspace, name: "descendant", parentId: removed.id)
    let sibling = try await repository.addGroup(workspaceId: workspace, name: "sibling", parentId: root.id)
    let removedKey = try await repository.addTranslation(key: "removed", groupId: descendant.id, workspaceId: workspace, excludedApps: [])
    let siblingKey = try await repository.addTranslation(key: "kept", groupId: sibling.id, workspaceId: workspace, excludedApps: [])
    _ = try await repository.upsertValue(keyId: removedKey.id, lang: "de", value: "Entfernt", translatedBy: "test", appId: nil)

    try await repository.deleteGroupSubtree(groupIds: [removed.id, descendant.id])

    let removedGroup = try await repository.fetchGroup(id: removed.id)
    let descendantGroup = try await repository.fetchGroup(id: descendant.id)
    let siblingGroup = try await repository.fetchGroup(id: sibling.id)
    let keys = try await repository.fetchKeysByWorkspaceId(workspaceId: workspace)
    let values = try await repository.fetchValues(forKeyIds: [removedKey.id])
    XCTAssertNil(removedGroup)
    XCTAssertNil(descendantGroup)
    XCTAssertEqual(siblingGroup?.id, sibling.id)
    XCTAssertTrue(keys.contains(where: { $0.id == siblingKey.id }))
    XCTAssertTrue(values.isEmpty)
  }
}
