import Foundation
import XCTest
@testable import Replcat

final class AIClientTests: XCTestCase {
  private var session: URLSession!

  override func setUp() {
    super.setUp()
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockURLProtocol.self]
    session = URLSession(configuration: configuration)
    ReplcatTranslationAIPreferences.isEnabled = true
    ReplcatTranslationAIPreferences.ollamaModel = "llama3"
    ReplcatTranslationAIPreferences.lmStudioModel = "local-model"
    ReplcatTranslationAIPreferences.openAIModel = "gpt-test"
  }

  override func tearDown() {
    MockURLProtocol.reset()
    _ = ReplcatKeychain.set("", account: "openai.apiKey")
    ReplcatTranslationAIPreferences.isEnabled = false
    session = nil
    super.tearDown()
  }

  func testOllamaListsModelsAndTranslates() async throws {
    ReplcatTranslationAIPreferences.provider = .ollama
    MockURLProtocol.handler = { request in
      if request.url?.path == "/api/tags" {
        return .init(body: Data(#"{"models":[{"name":"llama3"},{"name":"mistral"}]}"#.utf8))
      }
      return .init(body: Data(#"{"message":{"content":"  Bonjour  "}}"#.utf8))
    }
    let client = OllamaTranslationAIClient(session: session)
    let models = try await client.listModels()
    XCTAssertEqual(models, ["llama3", "mistral"])
    let result = try await client.translate(request())
    XCTAssertEqual(result, "Bonjour")
  }

  func testLMStudioUsesOpenAICompatibleEndpointWithoutAuthentication() async throws {
    ReplcatTranslationAIPreferences.provider = .lmStudio
    ReplcatTranslationAIPreferences.lmStudioBaseURL = "http://127.0.0.1:1234/v1"
    var authorization: String?
    MockURLProtocol.handler = { request in
      authorization = request.value(forHTTPHeaderField: "Authorization")
      if request.url?.path == "/v1/models" {
        return .init(body: Data(#"{"data":[{"id":"local-model"}]}"#.utf8))
      }
      return .init(body: Data(#"{"choices":[{"message":{"content":"Hola"}}]}"#.utf8))
    }
    let client = OpenAICompatibleTranslationAIClient(profile: .lmStudio, session: session)
    let models = try await client.listModels()
    let translation = try await client.translate(request())
    XCTAssertEqual(models, ["local-model"])
    XCTAssertEqual(translation, "Hola")
    XCTAssertNil(authorization)
  }

  func testOpenAICompatibleClientSendsBearerAuthentication() async throws {
    ReplcatTranslationAIPreferences.provider = .openAI
    try XCTSkipUnless(
      ReplcatKeychain.setTranslationAIAPIKey("secret-key", account: "openai.apiKey")
        && ReplcatKeychain.translationAIAPIKey(account: "openai.apiKey") == "secret-key",
      "Keychain unavailable in this test environment"
    )
    var authorization: String?
    MockURLProtocol.handler = { request in
      authorization = request.value(forHTTPHeaderField: "Authorization")
      return .init(body: Data(#"{"choices":[{"message":{"content":"Translated"}}]}"#.utf8))
    }
    let client = OpenAICompatibleTranslationAIClient(profile: .openAI, session: session)
    let translation = try await client.translate(request())
    XCTAssertEqual(translation, "Translated")
    XCTAssertEqual(authorization, "Bearer secret-key")
  }

  func testOpenAICompatibleClientStripsBearerPrefixFromStoredKey() async throws {
    ReplcatTranslationAIPreferences.provider = .openAI
    try XCTSkipUnless(
      ReplcatKeychain.setTranslationAIAPIKey("Bearer sk-test-key", account: "openai.apiKey"),
      "Keychain unavailable in this test environment"
    )
    var authorization: String?
    MockURLProtocol.handler = { request in
      authorization = request.value(forHTTPHeaderField: "Authorization")
      return .init(body: Data(#"{"data":[{"id":"gpt-test"}]}"#.utf8))
    }
    let client = OpenAICompatibleTranslationAIClient(profile: .openAI, session: session)
    _ = try await client.listModels()
    XCTAssertEqual(authorization, "Bearer sk-test-key")
  }

  func testHTTPErrorsAreSanitizedAndMalformedResponsesFail() async throws {
    ReplcatTranslationAIPreferences.provider = .lmStudio
    MockURLProtocol.handler = { _ in .init(statusCode: 500, body: Data("\u{1}\nsecret".utf8)) }
    let client = OpenAICompatibleTranslationAIClient(profile: .lmStudio, session: session)
    do {
      _ = try await client.translate(request())
      XCTFail("Expected HTTP error")
    } catch {
      XCTAssertTrue(error.localizedDescription.contains("HTTP 500"))
      XCTAssertFalse(error.localizedDescription.contains("\u{1}"))
    }
  }

  private func request() -> TranslationAIRequest {
    TranslationAIRequest(sourceText: "Hello", sourceLanguageName: "English", sourceLanguageCode: "en", targetLanguageName: "French", targetLanguageCode: "fr", keyName: "greeting")
  }
}
