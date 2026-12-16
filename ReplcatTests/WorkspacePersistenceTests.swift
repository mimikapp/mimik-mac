import CoreData
import XCTest
@testable import Replcat

final class WorkspacePersistenceTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var context: NSManagedObjectContext!
  private var source: WorkspaceLocalDataSource!
  private var repository: WorkspaceRepositoryImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    context = stack.makeContext()
    source = WorkspaceLocalDataSource(context: context)
    repository = WorkspaceRepositoryImpl(
      localSource: source,
      langRepo: LangRepository(dataSource: LangDataSource())
    )
  }

  override func tearDown() {
    repository = nil
    source = nil
    context = nil
    stack = nil
  }

  func testCreateFetchFindAndListWorkspaces() async throws {
    let first = try await repository.create(name: "Shop", description: "Main workspace")
    let second = try await repository.create(name: "Shop", description: "Separate workspace")

    let fetched = try await repository.getById(id: first.id)
    XCTAssertEqual(fetched?.id, first.id)
    XCTAssertEqual(fetched?.name, "Shop")
    XCTAssertEqual(fetched?.desc, "Main workspace")
    let all = try await repository.getAll()
    let matches = try await repository.findByName(name: "Shop")
    let missing = try await repository.getById(id: UUID())
    XCTAssertEqual(Set(all.map(\.id)), Set([first.id, second.id]))
    XCTAssertEqual(matches.count, 2)
    XCTAssertNil(missing)
  }

  func testCreateNormalizesNilDescriptionToEmptyString() async throws {
    let created = try await source.create(name: "Empty", description: nil)
    XCTAssertEqual(created.desc, "")
  }

  func testUpdatesDefaultLanguageAndVCSMetadata() async throws {
    let workspace = try await repository.create(name: "Shop", description: "")

    let valid = try await repository.switchDefaultLang(id: workspace.id, lang: "en")
    XCTAssertEqual(valid?.defLang, "en")
    let invalidLanguage = try await repository.switchDefaultLang(id: workspace.id, lang: "not-a-language")
    XCTAssertNil(invalidLanguage)

    let withPath = try await repository.setVcsRootPath(id: workspace.id, path: "/tmp/shop")
    XCTAssertEqual(withPath?.vcsRootPath, "/tmp/shop")
    let withHash = try await repository.setVcsLastCommittedContentHash(id: workspace.id, hash: "abc123")
    XCTAssertEqual(withHash?.vcsLastCommittedContentHash, "abc123")
    let cleared = try await repository.setVcsLastCommittedContentHash(id: workspace.id, hash: nil)
    XCTAssertNil(cleared?.vcsLastCommittedContentHash)
  }

  func testMissingWorkspaceUpdatesAreNoOps() async throws {
    let id = UUID()
    let language = try await repository.switchDefaultLang(id: id, lang: "en")
    let path = try await repository.setVcsRootPath(id: id, path: "/tmp/missing")
    let hash = try await repository.setVcsLastCommittedContentHash(id: id, hash: "hash")
    XCTAssertNil(language)
    XCTAssertNil(path)
    XCTAssertNil(hash)
    try await repository.saveAccessTime(id: id)
    try await repository.delete(id: id)
    let all = try await repository.getAll()
    XCTAssertTrue(all.isEmpty)
  }

  func testDeleteRemovesWorkspaceContentButPreservesOtherWorkspace() async throws {
    let removed = try await repository.create(name: "Remove", description: "")
    let survivor = try await repository.create(name: "Keep", description: "")
    let context = try XCTUnwrap(context)
    let removedIDs = try await context.perform { [context] in
      let group = TranslationGroupEntity(context: context)
      group.id = UUID(); group.workspaceId = removed.id; group.key = "root"; group.createdAt = Date(); group.updatedAt = Date()
      let key = TranslationKeyEntity(context: context)
      key.id = UUID(); key.workspaceId = removed.id; key.groupId = group.id; key.key = "title"; key.author = "{}"; key.createdAt = Date(); key.updatedAt = Date(); key.excludedAppsArray = []
      let value = TranslationValueEntity(context: context)
      value.id = UUID(); value.keyId = key.id; value.lang = "en"; value.value = "Title"; value.createdAt = Date(); value.updatedAt = Date()
      let app = AppEntity(context: context)
      app.id = UUID(); app.workspaceId = removed.id; app.name = "iOS"; app.desc = ""; app.appPlatformId = "ios"; app.createdAt = Date(); app.updatedAt = Date(); app.lastAccessed = Date()
      let lang = WorkspaceLangEntity(context: context)
      lang.id = UUID(); lang.workspaceId = removed.id; lang.code = "en"; lang.author = ""; lang.active = true; lang.createdAt = Date(); lang.updatedAt = Date()
      try context.save()
      return [group.id!, key.id!, value.id!, app.id!, lang.id!]
    }

    try await repository.delete(id: removed.id)
    let removedResult = try await repository.getById(id: removed.id)
    let survivorResult = try await repository.getById(id: survivor.id)
    XCTAssertNil(removedResult)
    XCTAssertEqual(survivorResult?.id, survivor.id)

    try await context.perform {
      for (entity, id) in zip(
        ["TranslationGroupEntity", "TranslationKeyEntity", "TranslationValueEntity", "AppEntity", "WorkspaceLangEntity"],
        removedIDs
      ) {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        let matches = try context.fetch(request)
        XCTAssertTrue(matches.isEmpty, entity)
      }
    }
  }
}
