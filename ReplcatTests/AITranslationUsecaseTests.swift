import XCTest
@testable import Replcat

final class AITranslationUsecaseTests: XCTestCase {
  private var stack: InMemoryCoreDataStack!
  private var repo: WSTranslationRepoImpl!
  private var workspaceRepo: WorkspaceRepositoryImpl!
  private var languagesRepo: WSLanguagesRepoImpl!

  override func setUpWithError() throws {
    stack = try InMemoryCoreDataStack()
    let context = stack.makeContext()
    let lang = LangRepository(dataSource: LangDataSource())
    workspaceRepo = WorkspaceRepositoryImpl(localSource: WorkspaceLocalDataSource(context: context), langRepo: lang)
    languagesRepo = WSLanguagesRepoImpl(localSource: WSLanguagesLocalDataSource(context: context))
    repo = WSTranslationRepoImpl(localKeySource: WSTranslationKeyLocalDataSource(context: context), localGroupSource: WSTranslationGroupLocalDataSource(context: context), localValueSource: WSTranslationValueLocalDataSource(context: context))
    ReplcatTranslationAIPreferences.isEnabled = true
    ReplcatTranslationAIPreferences.provider = .lmStudio
    ReplcatTranslationAIPreferences.lmStudioModel = "local-model"
  }

  override func tearDown() {
    ReplcatTranslationAIPreferences.isEnabled = false
    repo = nil; languagesRepo = nil; workspaceRepo = nil; stack = nil
  }

  func testProposeMissingOnlySkipsExistingTranslations() async throws {
    let workspace = try await workspaceRepo.create(name: "Shop", description: "")
    _ = try await workspaceRepo.switchDefaultLang(id: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "fr")
    let client = StubAIClient(responses: ["Bonjour"])
    let usecase = makeUsecase(client: client)

    let result = try await usecase.proposeForKey(workspaceId: workspace.id, keyName: "greeting", defaultLangCode: "en", sourceText: "Hello", existingValuesByLang: ["fr": "Déjà traduit"], mode: .missingOnly)
    XCTAssertTrue(result.isEmpty)
    XCTAssertEqual(client.requests.count, 0)
  }

  func testProposeAllTargetsTranslatesAndReturnsValues() async throws {
    let workspace = try await workspaceRepo.create(name: "Shop", description: "")
    _ = try await workspaceRepo.switchDefaultLang(id: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "en")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "fr")
    _ = try await languagesRepo.add(workspaceId: workspace.id, lang: "de")
    let client = StubAIClient(responses: ["Bonjour", "Hallo"])
    let result = try await makeUsecase(client: client).proposeForKey(workspaceId: workspace.id, keyName: "greeting", defaultLangCode: "en", sourceText: "Hello", existingValuesByLang: [:], mode: .allTargets)
    XCTAssertEqual(result, ["fr": "Bonjour", "de": "Hallo"])
    XCTAssertEqual(client.requests.count, 2)
  }

  private func makeUsecase(client: TranslationAIClient) -> AITranslationUsecase {
    AITranslationUsecase(client: client, repo: repo, getWorkspaceUsecase: GetWorkspaceUsecase(repo: workspaceRepo), langUsecase: AddLanguageUsecase(repo: languagesRepo, langRepo: LangRepository(dataSource: LangDataSource())), valueUsecase: TranslationValueUsecase(repo: repo))
  }
}

private final class StubAIClient: TranslationAIClient, @unchecked Sendable {
  var responses: [String]
  var requests: [TranslationAIRequest] = []
  init(responses: [String]) { self.responses = responses }
  func listModels() async throws -> [String] { ["stub"] }
  func translate(_ request: TranslationAIRequest) async throws -> String {
    requests.append(request)
    return responses.removeFirst()
  }
}
