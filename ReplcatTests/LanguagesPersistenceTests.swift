import XCTest
@testable import Replcat

final class LanguagesPersistenceTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var repository: WSLanguagesRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    repository = WSLanguagesRepoImpl(
      localSource: WSLanguagesLocalDataSource(context: stack.makeContext())
    )
  }

  override func tearDown() {
    repository = nil
    stack = nil
  }

  func testAddsLanguageAndListsOnlyTheRequestedWorkspace() async throws {
    let firstWorkspace = UUID()
    let secondWorkspace = UUID()
    let english = try await repository.add(workspaceId: firstWorkspace, lang: "en")
    let french = try await repository.add(workspaceId: firstWorkspace, lang: "fr")
    _ = try await repository.add(workspaceId: secondWorkspace, lang: "en")

    let languages = try await repository.getByWorkspaceId(workspaceId: firstWorkspace)
    XCTAssertEqual(Set(languages.compactMap(\.id)), Set([english.id!, french.id!]))
    let missing = try await repository.getByWorkspaceId(workspaceId: UUID())
    XCTAssertEqual(missing.count, 0)
  }

  func testAddingSameCodeToOneWorkspaceIsIdempotent() async throws {
    let workspace = UUID()
    let first = try await repository.add(workspaceId: workspace, lang: "en")
    let second = try await repository.add(workspaceId: workspace, lang: "en")

    XCTAssertEqual(first.id, second.id)
    let languages = try await repository.getByWorkspaceId(workspaceId: workspace)
    XCTAssertEqual(languages.count, 1)
  }

  func testSameCodeCanExistInDifferentWorkspaces() async throws {
    let first = try await repository.add(workspaceId: UUID(), lang: "en")
    let second = try await repository.add(workspaceId: UUID(), lang: "en")

    XCTAssertNotEqual(first.id, second.id)
  }

  func testNewLanguagesAreActiveAndTogglePersists() async throws {
    let language = try await repository.add(workspaceId: UUID(), lang: "de")
    XCTAssertTrue(language.active)

    let disabled = try await repository.toggleActiveStatus(id: language.id!)
    XCTAssertEqual(disabled?.id, language.id)
    XCTAssertFalse(disabled?.active ?? true)

    let enabled = try await repository.toggleActiveStatus(id: language.id!)
    XCTAssertTrue(enabled?.active ?? false)
  }

  func testMissingLanguageToggleIsANoOp() async throws {
    let result = try await repository.toggleActiveStatus(id: UUID())
    XCTAssertNil(result)
  }
}
