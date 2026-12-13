//
//  MimikTranslationAIPreferencesTests.swift
//  MimikTests
//

import XCTest
@testable import Mimik

final class MimikTranslationAIPreferencesTests: XCTestCase {
  override func tearDown() {
    MimikTranslationAIPreferences.isEnabled = false
    MimikTranslationAIPreferences.provider = .ollama
    MimikTranslationAIPreferences.ollamaModel = ""
    MimikTranslationAIPreferences.ollamaBaseURL = MimikTranslationAIPreferences.defaultOllamaBaseURL
    super.tearDown()
  }

  func testOllamaCanListModelsWithoutModelName() {
    MimikTranslationAIPreferences.isEnabled = true
    MimikTranslationAIPreferences.provider = .ollama
    MimikTranslationAIPreferences.ollamaModel = ""
    MimikTranslationAIPreferences.ollamaBaseURL = "127.0.0.1:11434"

    XCTAssertTrue(MimikTranslationAIPreferences.canListModels)
    XCTAssertFalse(MimikTranslationAIPreferences.isConfigured)
    XCTAssertEqual(
      MimikTranslationAIPreferences.normalizedOllamaBaseURL()?.scheme,
      "http"
    )
  }
}