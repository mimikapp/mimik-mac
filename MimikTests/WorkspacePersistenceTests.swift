import CoreData
import XCTest
@testable import Mimik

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
    XCTAssertEqual(try await repository.getAll().map(\.id), [first.id, second.id])
    XCTAssertEqual(try await repository.findByName(name: "Shop").count, 2)
    XCTAssertTrue(try await repository.getById(id: UUID()) == nil)
  }

  func testCreateNormalizesNilDescriptionToEmptyString() async throws {
    let created = try await source.create(name: "Empty", description: nil)
    XCTAssertEqual(created.desc, "")
  }

  func testUpdatesDefaultLanguageAndVCSMetadata() async throws {
    let workspace = try await repository.create(name: "Shop", description: "")

    let valid = try await repository.switchDefaultLang(id: workspace.id, lang: "en")
    XCTAssertEqual(valid?.defLang, "en")
    XCTAssertNil(try await repository.switchDefaultLang(id: workspace.id, lang: "not-a-language"))

    let withPath = try await repository.setVcsRootPath(id: workspace.id, path: "/tmp/shop")
    XCTAssertEqual(withPath?.vcsRootPath, "/tmp/shop")
    let withHash = try await repository.setVcsLastCommittedContentHash(id: workspace.id, hash: "abc123")
    XCTAssertEqual(withHash?.vcsLastCommittedContentHash, "abc123")
    let cleared = try await repository.setVcsLastCommittedContentHash(id: workspace.id, hash: nil)
    XCTAssertNil(cleared?.vcsLastCommittedContentHash)
  }

  func testMissingWorkspaceUpdatesAreNoOps() async throws {
    let id = UUID()
    XCTAssertNil(try await repository.switchDefaultLang(id: id, lang: "en"))
    XCTAssertNil(try await repository.setVcsRootPath(id: id, path: "/tmp/missing"))
    XCTAssertNil(try await repository.setVcsLastCommittedContentHash(id: id, hash: "hash"))
    try await repository.saveAccessTime(id: id)
    try await repository.delete(id: id)
    XCTAssertTrue(try await repository.getAll().isEmpty)
  }

  func testDeleteRemovesWorkspaceContentButPreservesOtherWorkspace() async throws {
    let removed = try await repository.create(name: "Remove", description: "")
    let survivor = try await repository.create(name: "Keep", description: "")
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
    XCTAssertNil(try await repository.getById(id: removed.id))
    XCTAssertEqual(try await repository.getById(id: survivor.id)?.id, survivor.id)

    try await context.perform {
      for (entity, id) in zip(
        ["TranslationGroupEntity", "TranslationKeyEntity", "TranslationValueEntity", "AppEntity", "WorkspaceLangEntity"],
        removedIDs
      ) {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        XCTAssertTrue(try context.fetch(request).isEmpty, entity)
      }
    }
  }
}
