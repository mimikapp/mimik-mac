import XCTest
@testable import Replcat

final class WorkspaceUsecaseTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var workspaceRepo: WorkspaceRepositoryImpl!
  private var appsRepo: WSAppsRepoImpl!
  private var languagesRepo: WSLanguagesRepoImpl!
  private var translationsRepo: WSTranslationRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    let context = stack.makeContext()
    workspaceRepo = WorkspaceRepositoryImpl(
      localSource: WorkspaceLocalDataSource(context: context),
      langRepo: LangRepository(dataSource: LangDataSource())
    )
    appsRepo = WSAppsRepoImpl(localSource: WSAppsLocalDataSource(context: context))
    languagesRepo = WSLanguagesRepoImpl(localSource: WSLanguagesLocalDataSource(context: context))
    translationsRepo = WSTranslationRepoImpl(
      localKeySource: WSTranslationKeyLocalDataSource(context: context),
      localGroupSource: WSTranslationGroupLocalDataSource(context: context),
      localValueSource: WSTranslationValueLocalDataSource(context: context)
    )
  }

  override func tearDown() {
    translationsRepo = nil
    languagesRepo = nil
    appsRepo = nil
    workspaceRepo = nil
    stack = nil
  }

  func testCreateWorkspaceValidatesRequiredFieldsAndDuplicateNames() async throws {
    let usecase = CreateWorkspaceUsecase(repo: workspaceRepo)
    let invalid = try await usecase.execute(name: "", description: "")
    XCTAssertNil(invalid.0)
    XCTAssertEqual(invalid.1, "Name is required")
    XCTAssertEqual(invalid.2, "Description is required")
    XCTAssertEqual(invalid.3, "Please fill in all fields")

    let created = try await usecase.execute(name: "Shop", description: "Main")
    XCTAssertNotNil(created.0)
    let duplicate = try await usecase.execute(name: "Shop", description: "Another")
    XCTAssertNil(duplicate.0)
    XCTAssertEqual(duplicate.1, "Name is already used")
  }

  func testUpdateWorkspaceRenamesAndRejectsDuplicates() async throws {
    let first = try await workspaceRepo.create(name: "Alpha", description: "One")
    _ = try await workspaceRepo.create(name: "Beta", description: "Two")
    let usecase = UpdateWorkspaceUsecase(repo: workspaceRepo)

    let empty = await usecase.execute(id: first.id, name: "   ", description: "One")
    XCTAssertNil(empty.0)
    XCTAssertEqual(empty.1, "Name is required")

    let duplicate = await usecase.execute(id: first.id, name: "Beta", description: "One")
    XCTAssertNil(duplicate.0)
    XCTAssertEqual(duplicate.1, "Name is already used")

    let renamed = await usecase.execute(id: first.id, name: "Alpha Prime", description: "Updated")
    XCTAssertEqual(renamed.0?.name, "Alpha Prime")
    XCTAssertEqual(renamed.0?.desc, "Updated")

    let unchanged = await usecase.execute(id: first.id, name: "Alpha Prime", description: "Updated again")
    XCTAssertEqual(unchanged.0?.name, "Alpha Prime")
    XCTAssertEqual(unchanged.0?.desc, "Updated again")
  }

  func testGetWorkspaceReturnsNotFoundAndListsAll() async throws {
    let first = try await workspaceRepo.create(name: "One", description: "")
    _ = try await workspaceRepo.create(name: "Two", description: "")
    let usecase = GetWorkspaceUsecase(repo: workspaceRepo)

    let fetched = try await usecase.get(id: first.id)
    let all = try await usecase.getAll()
    XCTAssertEqual(fetched.id, first.id)
    XCTAssertEqual(all.count, 2)
    do {
      _ = try await usecase.get(id: UUID())
      XCTFail("Expected missing workspace error")
    } catch {
      XCTAssertEqual((error as NSError).domain, "Workspace not found")
    }
  }

  func testAddAppValidatesAndRejectsDuplicateNameAndPlatform() async throws {
    let workspace = try await workspaceRepo.create(name: "Shop", description: "")
    let usecase = AddAppUseCase(repo: workspaceRepo, appsRepo: appsRepo)
    let invalid = try await usecase.execute(name: "", description: "", workspaceId: workspace.id, appPlatformId: "ios")
    XCTAssertNil(invalid.0)
    XCTAssertEqual(invalid.3, "Please fill in all fields")

    let created = try await usecase.execute(name: "Shop iOS", description: "iOS app", workspaceId: workspace.id, appPlatformId: "ios")
    XCTAssertNotNil(created.0)
    let duplicate = try await usecase.execute(name: "Shop iOS", description: "Other", workspaceId: workspace.id, appPlatformId: "ios")
    XCTAssertNil(duplicate.0)
    XCTAssertEqual(duplicate.1, "Name is already used")
    let differentPlatform = try await usecase.execute(name: "Shop iOS", description: "Android app", workspaceId: workspace.id, appPlatformId: "android")
    XCTAssertNotNil(differentPlatform.0)
  }

  func testLanguageUsecasesAddListAndToggle() async throws {
    let workspace = UUID()
    let add = AddLanguageUsecase(repo: languagesRepo, langRepo: LangRepository(dataSource: LangDataSource()))
    let added = try await add.add(lang: "en", workspaceId: workspace)
    XCTAssertEqual(added.code, "en")
    XCTAssertTrue(added.active)
    let addedLanguages = try await add.getAddedLanguages(workspaceId: workspace)
    XCTAssertTrue(addedLanguages.keys.contains("en"))

    let toggle = ToggleLangStatusUsecase(repo: languagesRepo)
    let disabled = try await toggle.execute(languageId: added.id)
    XCTAssertFalse(disabled?.active ?? true)
  }

  func testSwitchDefaultLanguageRejectsUnknownCode() async throws {
    let workspace = try await workspaceRepo.create(name: "Shop", description: "")
    let usecase = SwitchDefaultLanguageUsecase(repo: workspaceRepo)
    let invalid = try await usecase.execute(id: workspace.id, lang: "not-a-language")
    let valid = try await usecase.execute(id: workspace.id, lang: "en")
    XCTAssertNil(invalid)
    XCTAssertEqual(valid?.defLang, "en")
  }

  func testDashboardCountsActiveLanguagesAndTranslationCompleteness() async throws {
    let workspace = try await workspaceRepo.create(name: "Shop", description: "")
    _ = try await workspaceRepo.switchDefaultLang(id: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "fr")
    let root = try await translationsRepo.addDefGroup(workspaceId: workspace.id)
    let group = try await translationsRepo.addGroup(workspaceId: workspace.id, name: "checkout", parentId: root.id)
    let complete = try await translationsRepo.addTranslation(key: "title", groupId: group.id, workspaceId: workspace.id, excludedApps: [])
    let incomplete = try await translationsRepo.addTranslation(key: "subtitle", groupId: group.id, workspaceId: workspace.id, excludedApps: [])
    _ = try await translationsRepo.upsertValue(keyId: complete.id, lang: "en", value: "Title", translatedBy: "test", appId: nil)
    _ = try await translationsRepo.upsertValue(keyId: complete.id, lang: "fr", value: "Titre", translatedBy: "test", appId: nil)
    _ = try await translationsRepo.upsertValue(keyId: incomplete.id, lang: "en", value: "Subtitle", translatedBy: "test", appId: nil)
    _ = try await appsRepo.create(name: "iOS", description: "", workspaceId: workspace.id, appPlatformId: "ios")

    let usecase = WorkspaceDashboardStatsUsecase(
      translationRepo: translationsRepo,
      listAppsUsecase: ListWorkspaceAppsUsecase(repo: appsRepo),
      langUsecase: AddLanguageUsecase(repo: languagesRepo, langRepo: LangRepository(dataSource: LangDataSource())),
      getWorkspaceUsecase: GetWorkspaceUsecase(repo: workspaceRepo)
    )
    let stats = try await usecase.load(workspaceId: workspace.id)
    XCTAssertEqual(stats.appCount, 1)
    XCTAssertEqual(stats.activeLanguageCount, 2)
    XCTAssertEqual(stats.groupCount, 1)
    XCTAssertEqual(stats.keyCount, 2)
    XCTAssertEqual(stats.filledTranslationSlots, 3)
    XCTAssertEqual(stats.totalTranslationSlots, 4)
    XCTAssertEqual(stats.fullyTranslatedKeyCount, 1)
    XCTAssertEqual(stats.keysMissingDefaultCount, 0)
  }
}
