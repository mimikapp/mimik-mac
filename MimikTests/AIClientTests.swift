import Foundation
import XCTest
@testable import Mimik

final class AIClientTests: XCTestCase {
  private var session: URLSession!

  override func setUp() {
    super.setUp()
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockURLProtocol.self]
    session = URLSession(configuration: configuration)
    MimikTranslationAIPreferences.isEnabled = true
    MimikTranslationAIPreferences.ollamaModel = "llama3"
    MimikTranslationAIPreferences.lmStudioModel = "local-model"
    MimikTranslationAIPreferences.openAIModel = "gpt-test"
  }

  override func tearDown() {
    MockURLProtocol.reset()
    _ = MimikKeychain.set("", account: "openai.apiKey")
    MimikTranslationAIPreferences.isEnabled = false
    session = nil
    super.tearDown()
  }

  func testOllamaListsModelsAndTranslates() async throws {
    MimikTranslationAIPreferences.provider = .ollama
    MockURLProtocol.handler = { request in
      if request.url?.path == "/api/tags" {
        return .init(body: Data(#"{"models":[{"name":"llama3"},{"name":"mistral"}]}"#.utf8))
      }
      return .init(body: Data(#"{"message":{"content":"  Bonjour  "}}"#.utf8))
    }
    let client = OllamaTranslationAIClient(session: session)
    XCTAssertEqual(try await client.listModels(), ["llama3", "mistral"])
    let result = try await client.translate(request())
    XCTAssertEqual(result, "Bonjour")
  }

  func testLMStudioUsesOpenAICompatibleEndpointWithoutAuthentication() async throws {
    MimikTranslationAIPreferences.provider = .lmStudio
    MimikTranslationAIPreferences.lmStudioBaseURL = "http://127.0.0.1:1234/v1"
    var authorization: String?
    MockURLProtocol.handler = { request in
      authorization = request.value(forHTTPHeaderField: "Authorization")
      if request.url?.path == "/v1/models" {
        return .init(body: Data(#"{"data":[{"id":"local-model"}]}"#.utf8))
      }
      return .init(body: Data(#"{"choices":[{"message":{"content":"Hola"}}]}"#.utf8))
    }
    let client = OpenAICompatibleTranslationAIClient(profile: .lmStudio, session: session)
    XCTAssertEqual(try await client.listModels(), ["local-model"])
    XCTAssertEqual(try await client.translate(request()), "Hola")
    XCTAssertNil(authorization)
  }

  func testOpenAICompatibleClientSendsBearerAuthentication() async throws {
    MimikTranslationAIPreferences.provider = .openAI
    _ = MimikKeychain.set("secret-key", account: "openai.apiKey")
    var authorization: String?
    MockURLProtocol.handler = { request in
      authorization = request.value(forHTTPHeaderField: "Authorization")
      return .init(body: Data(#"{"choices":[{"message":{"content":"Translated"}}]}"#.utf8))
    }
    let client = OpenAICompatibleTranslationAIClient(profile: .openAI, session: session)
    XCTAssertEqual(try await client.translate(request()), "Translated")
    XCTAssertEqual(authorization, "Bearer secret-key")
  }

  func testHTTPErrorsAreSanitizedAndMalformedResponsesFail() async throws {
    MimikTranslationAIPreferences.provider = .lmStudio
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
