import XCTest
@testable import Replcat

final class TranslationUsecaseTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var repo: WSTranslationRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    let context = stack.makeContext()
    repo = WSTranslationRepoImpl(
      localKeySource: WSTranslationKeyLocalDataSource(context: context),
      localGroupSource: WSTranslationGroupLocalDataSource(context: context),
      localValueSource: WSTranslationValueLocalDataSource(context: context)
    )
  }

  override func tearDown() {
    repo = nil
    stack = nil
  }

  func testListGroupsCreatesRootAndSeparatesItFromUserGroups() async throws {
    let usecase = ListTranslationsUsecase(repo: repo)
    let workspace = UUID()
    let first = try await usecase.getGroups(workspaceId: workspace)
    XCTAssertEqual(first.0.key, DEFAULT_KEY_ROOT_TRANSLATION_GROUP)
    XCTAssertTrue(first.1.isEmpty)

    _ = try await CreateTranslationUsecase(repo: repo).create(workspaceId: workspace, key: "checkout", parentGroupId: first.0.id)
    let second = try await usecase.getGroups(workspaceId: workspace)
    XCTAssertEqual(second.0.id, first.0.id)
    XCTAssertEqual(second.1.map(\.key), ["checkout"])
  }

  func testCreateAndRenameUsecasesDelegateValidationToRepository() async throws {
    let workspace = UUID()
    let root = try await repo.addDefGroup(workspaceId: workspace)
    let createGroup = CreateTranslationUsecase(repo: repo)
    let group = try await createGroup.create(workspaceId: workspace, key: "checkout", parentGroupId: root.id)
    let createKey = CreateTranslationKeyUsecase(repo: repo)
    let key = try await createKey.create(workspaceId: workspace, groupId: group.id, key: "title")
    XCTAssertEqual(key.key, "title")

    let renamed = try await RenameTranslationGroupUsecase(repo: repo).rename(
      workspaceId: workspace, groupId: group.id, parentGroupId: root.id, name: "payment"
    )
    XCTAssertEqual(renamed.key, "payment")
  }

  func testGroupDetailReadsChildrenKeysAndThrowsForMissingGroup() async throws {
    let workspace = UUID()
    let root = try await repo.addDefGroup(workspaceId: workspace)
    let child = try await repo.addGroup(workspaceId: workspace, name: "checkout", parentId: root.id)
    let key = try await repo.addTranslation(key: "title", groupId: child.id, workspaceId: workspace, excludedApps: [])
    let usecase = TranslationGroupDetailUsecase(repo: repo)

    let fetchedGroup = try await usecase.getGroup(id: child.id)
    let children = try await usecase.getChildren(id: root.id)
    let keys = try await usecase.getKeys(groupId: child.id)
    XCTAssertEqual(fetchedGroup.id, child.id)
    XCTAssertEqual(children.map(\.id), [child.id])
    XCTAssertEqual(keys.map(\.id), [key.id])
    do {
      _ = try await usecase.getGroup(id: UUID())
      XCTFail("Expected missing group error")
    } catch let error as FetchError {
      guard case .NotFound = error else { XCTFail("Unexpected fetch error"); return }
    }
  }

  func testValueUsecaseSavesReadsAndRemovesAppOverride() async throws {
    let workspace = UUID()
    let root = try await repo.addDefGroup(workspaceId: workspace)
    let key = try await repo.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])
    let appID = UUID()
    let usecase = TranslationValueUsecase(repo: repo)
    _ = try await usecase.save(keyId: key.id, lang: "en", value: "Title")
    _ = try await usecase.save(keyId: key.id, lang: "en", value: "Titre", appId: appID)
    let initialValues = try await usecase.getValues(forKeyId: key.id)
    XCTAssertEqual(initialValues.count, 2)
    try await usecase.removeOverride(keyId: key.id, lang: "en", appId: appID)
    let values = try await usecase.getValues(forKeyId: key.id)
    XCTAssertEqual(values.count, 1)
    XCTAssertNil(values.first?.appId)
  }

  func testUpdateExcludedAppsAndDeleteKeyRemoveRelatedData() async throws {
    let workspace = UUID()
    let root = try await repo.addDefGroup(workspaceId: workspace)
    let key = try await repo.addTranslation(key: "title", groupId: root.id, workspaceId: workspace, excludedApps: [])
    _ = try await repo.upsertValue(keyId: key.id, lang: "en", value: "Title", translatedBy: "test", appId: nil)
    let updated = try await UpdateKeyExcludedAppsUsecase(repo: repo).update(keyId: key.id, excludedApps: [UUID()])
    XCTAssertEqual(updated.excludedApps.count, 1)

    try await TranslationGroupDetailUsecase(repo: repo).deleteKey(id: key.id)
    let remainingKeys = try await repo.fetchKeysByWorkspaceId(workspaceId: workspace)
    let remainingValues = try await repo.fetchValues(forKeyIds: [key.id])
    XCTAssertTrue(remainingKeys.isEmpty)
    XCTAssertTrue(remainingValues.isEmpty)
  }

  func testDeleteGroupUsecaseDeletesNestedGroupsKeysAndValues() async throws {
    let workspace = UUID()
    let root = try await repo.addDefGroup(workspaceId: workspace)
    let child = try await repo.addGroup(workspaceId: workspace, name: "checkout", parentId: root.id)
    let nested = try await repo.addGroup(workspaceId: workspace, name: "payment", parentId: child.id)
    let key = try await repo.addTranslation(key: "title", groupId: nested.id, workspaceId: workspace, excludedApps: [])
    _ = try await repo.upsertValue(keyId: key.id, lang: "fr", value: "Titre", translatedBy: "test", appId: nil)

    try await DeleteTranslationGroupUsecase(repo: repo).delete(groupId: child.id, workspaceId: workspace)

    let childResult = try await repo.fetchGroup(id: child.id)
    let nestedResult = try await repo.fetchGroup(id: nested.id)
    let values = try await repo.fetchValues(forKeyIds: [key.id])
    XCTAssertNil(childResult)
    XCTAssertNil(nestedResult)
    XCTAssertTrue(values.isEmpty)
  }
}
