import Foundation
import XCTest
@testable import Replcat

final class AIProviderPolicyTests: XCTestCase {
  override func tearDown() {
    ReplcatTranslationAIPreferences.isEnabled = false
    ReplcatTranslationAIPreferences.provider = .ollama
    ReplcatTranslationAIPreferences.cursorAllowsCustomAPIHost = false
    ReplcatTranslationAIPreferences.ollamaBaseURL = ReplcatTranslationAIPreferences.defaultOllamaBaseURL
    ReplcatTranslationAIPreferences.lmStudioBaseURL = ReplcatTranslationAIPreferences.defaultLMStudioBaseURL
    ReplcatTranslationAIPreferences.lmStudioModel = ""
    super.tearDown()
  }

  func testLocalProvidersAllowLoopbackHTTPOnly() throws {
    for provider in [ReplcatTranslationAIPreferences.Provider.ollama, .lmStudio] {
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
    ReplcatTranslationAIPreferences.cursorAllowsCustomAPIHost = true
    XCTAssertNoThrow(try TranslationAIOutboundURLPolicy.validate(URL(string: "https://cursor.example/v1")!, for: .cursor))
  }

  func testLMStudioDefaultsAndConfigurationRequireAModel() {
    XCTAssertEqual(ReplcatTranslationAIPreferences.defaultLMStudioBaseURL, "http://127.0.0.1:1234/v1")
    ReplcatTranslationAIPreferences.isEnabled = true
    ReplcatTranslationAIPreferences.provider = .lmStudio
    ReplcatTranslationAIPreferences.lmStudioModel = ""
    XCTAssertTrue(ReplcatTranslationAIPreferences.canListModels)
    XCTAssertFalse(ReplcatTranslationAIPreferences.isConfigured)
    ReplcatTranslationAIPreferences.lmStudioModel = "local-model"
    XCTAssertTrue(ReplcatTranslationAIPreferences.isConfigured)
  }

  func testDisabledAIIsNeverConfiguredOrListable() {
    ReplcatTranslationAIPreferences.isEnabled = false
    ReplcatTranslationAIPreferences.provider = .lmStudio
    ReplcatTranslationAIPreferences.lmStudioModel = "local-model"
    XCTAssertFalse(ReplcatTranslationAIPreferences.canListModels)
    XCTAssertFalse(ReplcatTranslationAIPreferences.isConfigured)
  }
}
