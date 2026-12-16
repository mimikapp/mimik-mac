//
//  ReplcatTranslationAIPreferencesTests.swift
//  ReplcatTests
//

import XCTest
@testable import Replcat

final class ReplcatTranslationAIPreferencesTests: XCTestCase {
  override func tearDown() {
    ReplcatTranslationAIPreferences.isEnabled = false
    ReplcatTranslationAIPreferences.provider = .ollama
    ReplcatTranslationAIPreferences.ollamaModel = ""
    ReplcatTranslationAIPreferences.ollamaBaseURL = ReplcatTranslationAIPreferences.defaultOllamaBaseURL
    super.tearDown()
  }

  func testExperimentalProvidersAreCloudOnly() {
    XCTAssertFalse(ReplcatTranslationAIPreferences.Provider.ollama.isExperimental)
    XCTAssertFalse(ReplcatTranslationAIPreferences.Provider.lmStudio.isExperimental)
    for provider in [
      ReplcatTranslationAIPreferences.Provider.openAI,
      .anthropic,
      .cursor,
      .gemini,
    ] {
      XCTAssertTrue(provider.isExperimental)
      XCTAssertTrue(provider.settingsPickerLabel.contains("Experimental"))
    }
  }

  func testOllamaCanListModelsWithoutModelName() {
    ReplcatTranslationAIPreferences.isEnabled = true
    ReplcatTranslationAIPreferences.provider = .ollama
    ReplcatTranslationAIPreferences.ollamaModel = ""
    ReplcatTranslationAIPreferences.ollamaBaseURL = "127.0.0.1:11434"

    XCTAssertTrue(ReplcatTranslationAIPreferences.canListModels)
    XCTAssertFalse(ReplcatTranslationAIPreferences.isConfigured)
    XCTAssertEqual(
      ReplcatTranslationAIPreferences.normalizedOllamaBaseURL()?.scheme,
      "http"
    )
  }
}