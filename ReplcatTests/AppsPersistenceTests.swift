import XCTest
@testable import Replcat

final class AppsPersistenceTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var repository: WSAppsRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    repository = WSAppsRepoImpl(localSource: WSAppsLocalDataSource(context: stack.makeContext()))
  }

  override func tearDown() {
    repository = nil
    stack = nil
  }

  func testCreateFetchAndListAppsByWorkspace() async throws {
    let firstWorkspace = UUID()
    let secondWorkspace = UUID()
    let ios = try await repository.create(name: "Shop", description: "iOS app", workspaceId: firstWorkspace, appPlatformId: "ios")
    let android = try await repository.create(name: "Shop", description: "Android app", workspaceId: firstWorkspace, appPlatformId: "android")
    _ = try await repository.create(name: "Other", description: "", workspaceId: secondWorkspace, appPlatformId: "ios")

    let fetched = try await repository.getById(id: ios.id)
    XCTAssertEqual(fetched?.id, ios.id)
    XCTAssertEqual(fetched?.desc, "iOS app")
    let firstApps = try await repository.getByWorkspaceId(workspaceId: firstWorkspace)
    XCTAssertEqual(Set(firstApps.map(\.id)), Set([ios.id, android.id]))
    let secondApps = try await repository.getByWorkspaceId(workspaceId: secondWorkspace)
    let missingApps = try await repository.getByWorkspaceId(workspaceId: UUID())
    XCTAssertEqual(secondApps.count, 1)
    XCTAssertEqual(missingApps.count, 0)
  }

  func testFindByNameRequiresWorkspaceAndPlatform() async throws {
    let workspace = UUID()
    let otherWorkspace = UUID()
    _ = try await repository.create(name: "Shop", description: "iOS", workspaceId: workspace, appPlatformId: "ios")
    _ = try await repository.create(name: "Shop", description: "Android", workspaceId: workspace, appPlatformId: "android")
    _ = try await repository.create(name: "Shop", description: "Other", workspaceId: otherWorkspace, appPlatformId: "ios")

    let iosMatches = try await repository.findByName(name: "Shop", workspaceId: workspace, appPlatformId: "ios")
    XCTAssertEqual(iosMatches.count, 1)
    XCTAssertEqual(iosMatches.first?.appPlatformId, "ios")
    let webMatches = try await repository.findByName(name: "Shop", workspaceId: workspace, appPlatformId: "web")
    XCTAssertEqual(webMatches.count, 0)
  }

  func testAccessTimeUpdateChangesOnlyTargetApp() async throws {
    let workspace = UUID()
    let first = try await repository.create(name: "One", description: "", workspaceId: workspace, appPlatformId: "ios")
    let second = try await repository.create(name: "Two", description: "", workspaceId: workspace, appPlatformId: "android")
    let before = first.lastAccessed

    try await Task.sleep(for: .milliseconds(10))
    try await repository.saveAccessTime(id: first.id)

    let updated = try await repository.getById(id: first.id)
    let untouched = try await repository.getById(id: second.id)
    XCTAssertGreaterThan(updated?.lastAccessed ?? .distantPast, before)
    XCTAssertEqual(untouched?.lastAccessed, second.lastAccessed)
  }

  func testMissingAppOperationsAreNoOps() async throws {
    let missing = UUID()
    let missingApp = try await repository.getById(id: missing)
    XCTAssertNil(missingApp)
    try await repository.saveAccessTime(id: missing)
    try await repository.delete(id: missing)
    let apps = try await repository.getByWorkspaceId(workspaceId: UUID())
    XCTAssertTrue(apps.isEmpty)
  }

  func testDeleteRemovesOnlySelectedApp() async throws {
    let workspace = UUID()
    let deleted = try await repository.create(name: "Delete", description: "", workspaceId: workspace, appPlatformId: "ios")
    let survivor = try await repository.create(name: "Keep", description: "", workspaceId: workspace, appPlatformId: "android")

    try await repository.delete(id: deleted.id)

    let deletedResult = try await repository.getById(id: deleted.id)
    let survivorResult = try await repository.getById(id: survivor.id)
    let remaining = try await repository.getByWorkspaceId(workspaceId: workspace)
    XCTAssertNil(deletedResult)
    XCTAssertEqual(survivorResult?.id, survivor.id)
    XCTAssertEqual(remaining.map(\.id), [survivor.id])
  }
}
