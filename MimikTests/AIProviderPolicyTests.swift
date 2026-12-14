import Foundation
import XCTest
@testable import Mimik

final class AIProviderPolicyTests: XCTestCase {
  override func tearDown() {
    MimikTranslationAIPreferences.isEnabled = false
    MimikTranslationAIPreferences.provider = .ollama
    MimikTranslationAIPreferences.cursorAllowsCustomAPIHost = false
    MimikTranslationAIPreferences.ollamaBaseURL = MimikTranslationAIPreferences.defaultOllamaBaseURL
    MimikTranslationAIPreferences.lmStudioBaseURL = MimikTranslationAIPreferences.defaultLMStudioBaseURL
    MimikTranslationAIPreferences.lmStudioModel = ""
    super.tearDown()
  }

  func testLocalProvidersAllowLoopbackHTTPOnly() throws {
    for provider in [MimikTranslationAIPreferences.Provider.ollama, .lmStudio] {
      for host in ["127.0.0.1", "localhost", "[::1]"] {
        XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "http://\(host):1234/v1")!, for: provider), "\(provider) \(host)")
      }
      XCTAssertThrowsError(try TranslationAIOutboundURLPolicy.validate(URL(string: "http://192.168.1.10:1234")!, for: provider))
    }
  }

  func testLocalProvidersAllowHTTPSRemoteHosts() {
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://remote.example/v1")!, for: .ollama))
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://remote.example/v1")!, for: .lmStudio))
  }

  func testCloudProvidersRequireTheirApprovedHTTPSHosts() {
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://api.openai.com/v1")!, for: .openAI))
    XCTAssertThrowsError(try TranslationAIOutboundURLPolicy.validate(URL(string: "http://api.openai.com/v1")!, for: .openAI))
    XCTAssertThrowsError(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://evil.example/v1")!, for: .openAI))
    XCTAssertThrowsError(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://api.openai.com/v1")!, for: .anthropic))
  }

  func testCursorKnownHostNeedsNoOptInButCustomHostDoes() {
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://api2.cursor.sh/v1")!, for: .cursor))
    XCTAssertThrowsError(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://cursor.example/v1")!, for: .cursor))
    MimikTranslationAIPreferences.cursorAllowsCustomAPIHost = true
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://cursor.example/v1")!, for: .cursor))
  }

  func testLMStudioDefaultsAndConfigurationRequireAModel() {
    XCTAssertEqual(MimikTranslationAIPreferences.defaultLMStudioBaseURL, "http://127.0.0.1:1234/v1")
    MimikTranslationAIPreferences.isEnabled = true
    MimikTranslationAIPreferences.provider = .lmStudio
    MimikTranslationAIPreferences.lmStudioModel = ""
    XCTAssertTrue(MimikTranslationAIPreferences.canListModels)
    XCTAssertFalse(MimikTranslationAIPreferences.isConfigured)
    MimikTranslationAIPreferences.lmStudioModel = "local-model"
    XCTAssertTrue(MimikTranslationAIPreferences.isConfigured)
  }

  func testDisabledAIIsNeverConfiguredOrListable() {
    MimikTranslationAIPreferences.isEnabled = false
    MimikTranslationAIPreferences.provider = .lmStudio
    MimikTranslationAIPreferences.lmStudioModel = "local-model"
    XCTAssertFalse(MimikTranslationAIPreferences.canListModels)
    XCTAssertFalse(MimikTranslationAIPreferences.isConfigured)
  }
}
