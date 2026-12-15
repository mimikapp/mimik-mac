//
//  TranslationAISettingsViewModel.swift
//  Mimik
//

import Foundation
#if os(macOS)
import AppKit
#endif

@Observable
final class TranslationAISettingsViewModel {
  private let aiUsecase: AITranslationUsecase

  init(aiUsecase: AITranslationUsecase) {
    self.aiUsecase = aiUsecase
    loadFromPreferences()
  }

  var isEnabled: Bool = false
  var provider: MimikTranslationAIPreferences.Provider = .ollama
  var ollamaBaseURL: String = MimikTranslationAIPreferences.defaultOllamaBaseURL
  var ollamaModel: String = ""
  var lmStudioBaseURL: String = MimikTranslationAIPreferences.defaultLMStudioBaseURL
  var lmStudioModel: String = ""
  var openAIModel: String = MimikTranslationAIPreferences.defaultOpenAIModel
  var anthropicModel: String = MimikTranslationAIPreferences.defaultAnthropicModel
  var cursorModel: String = MimikTranslationAIPreferences.defaultCursorModel
  var cursorBaseURL: String = MimikTranslationAIPreferences.defaultCursorBaseURL
  var geminiModel: String = MimikTranslationAIPreferences.defaultGeminiModel
  var cursorAllowsCustomAPIHost: Bool = false

  /// Typed API key material — cleared when leaving Settings; never loaded from Keychain into memory.
  var openAIAPIKey: String = ""
  var anthropicAPIKey: String = ""
  var cursorAPIKey: String = ""
  var geminiAPIKey: String = ""

  var hasOpenAIAPIKey = false
  var hasAnthropicAPIKey = false
  var hasCursorAPIKey = false
  var hasGeminiAPIKey = false

  var availableModels: [String] = []
  var modelsState: ViewState<String> = .idle()
  var testState: ViewState<String> = .idle()
  var statusMessage: String?

  /// Set when the user entered a key but Keychain storage failed on the last `persist()`.
  private(set) var lastAPIKeyKeychainSaveFailed = false

  func loadFromPreferences() {
    isEnabled = MimikTranslationAIPreferences.isEnabled
    provider = MimikTranslationAIPreferences.provider
    ollamaBaseURL = MimikTranslationAIPreferences.ollamaBaseURL
    ollamaModel = MimikTranslationAIPreferences.ollamaModel
    lmStudioBaseURL = MimikTranslationAIPreferences.lmStudioBaseURL
    lmStudioModel = MimikTranslationAIPreferences.lmStudioModel
    openAIModel = MimikTranslationAIPreferences.openAIModel
    anthropicModel = MimikTranslationAIPreferences.anthropicModel
    cursorModel = MimikTranslationAIPreferences.cursorModel
    cursorBaseURL = MimikTranslationAIPreferences.cursorBaseURL
    geminiModel = MimikTranslationAIPreferences.geminiModel
    cursorAllowsCustomAPIHost = MimikTranslationAIPreferences.cursorAllowsCustomAPIHost
    refreshAPIKeyPresenceFlags()
    clearSensitiveFieldsFromMemory()
    availableModels = []
  }

  func providerDidChange() {
    availableModels = []
    resetActionFeedback()
    persist()
  }

  func resetActionFeedback() {
    modelsState = .idle()
    testState = .idle()
    statusMessage = nil
  }

  func persist() {
    MimikTranslationAIPreferences.isEnabled = isEnabled
    MimikTranslationAIPreferences.provider = provider
    MimikTranslationAIPreferences.ollamaBaseURL = ollamaBaseURL
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.ollamaModel = ollamaModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.lmStudioBaseURL = lmStudioBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.lmStudioModel = lmStudioModel.trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.openAIModel = openAIModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.anthropicModel = anthropicModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.cursorModel = cursorModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.cursorBaseURL = cursorBaseURL
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.geminiModel = geminiModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    MimikTranslationAIPreferences.cursorAllowsCustomAPIHost = cursorAllowsCustomAPIHost

    lastAPIKeyKeychainSaveFailed = false
    persistAPIKeyIfNeeded(openAIAPIKey, account: "openai.apiKey", hasFlag: \.hasOpenAIAPIKey)
    persistAPIKeyIfNeeded(anthropicAPIKey, account: "anthropic.apiKey", hasFlag: \.hasAnthropicAPIKey)
    persistAPIKeyIfNeeded(cursorAPIKey, account: "cursor.apiKey", hasFlag: \.hasCursorAPIKey)
    persistAPIKeyIfNeeded(geminiAPIKey, account: "gemini.apiKey", hasFlag: \.hasGeminiAPIKey)
  }

  /// Ends active text editing so `SecureField` bindings flush before save (macOS).
  static func endActiveFieldEditing() {
    #if os(macOS)
    NSApp.keyWindow?.makeFirstResponder(nil)
    #endif
  }

  /// Call before Load models / Test connection so pasted keys are committed to the view model.
  func runAfterFieldEditingCommits(_ action: @escaping () -> Void) {
    Self.endActiveFieldEditing()
    DispatchQueue.main.async(execute: action)
  }

  func clearStoredAPIKey(account: String, field: ReferenceWritableKeyPath<TranslationAISettingsViewModel, String>, hasFlag: ReferenceWritableKeyPath<TranslationAISettingsViewModel, Bool>) {
    _ = MimikKeychain.set("", account: account)
    self[keyPath: field] = ""
    self[keyPath: hasFlag] = false
    availableModels = []
    resetActionFeedback()
  }

  func clearSensitiveFieldsFromMemory() {
    openAIAPIKey = ""
    anthropicAPIKey = ""
    cursorAPIKey = ""
    geminiAPIKey = ""
  }

  func refreshModels() {
    persist()
    testState = .idle()
    statusMessage = nil
    if let blocking = providerActionBlockingMessage(requiresFullConfiguration: false) {
      modelsState = .failure(error: blocking)
      return
    }
    modelsState = .loading()
    Task {
      do {
        let models = try await aiUsecase.listAvailableModels()
        await MainActor.run {
          self.availableModels = models
          self.syncModelSelection(from: models)
          self.modelsState = .idle()
          self.statusMessage = models.isEmpty
            ? emptyModelsMessage()
            : "Found \(models.count) model(s)."
        }
      } catch {
        await MainActor.run {
          self.modelsState = .failure(error: error.localizedDescription)
          self.statusMessage = nil
        }
      }
    }
  }

  func testConnection() {
    persist()
    modelsState = .idle()
    statusMessage = nil
    if let blocking = providerActionBlockingMessage(requiresFullConfiguration: true) {
      testState = .failure(error: blocking)
      return
    }
    testState = .loading()
    Task {
      do {
        let sample = try await aiUsecase.testTranslateSample()
        await MainActor.run {
          self.testState = .idle()
          self.statusMessage = "Connection OK. Sample: \"Hello\" → \"\(sample)\""
        }
      } catch {
        await MainActor.run {
          self.testState = .failure(error: error.localizedDescription)
        }
      }
    }
  }

  var cursorHostRequiresCustomOptIn: Bool {
    guard let url = MimikTranslationAIPreferences.normalizedCursorBaseURL() else { return false }
    return !TranslationAIOutboundURLPolicy.isKnownCursorHost(url)
  }

  private func persistAPIKeyIfNeeded(
    _ value: String,
    account: String,
    hasFlag: ReferenceWritableKeyPath<TranslationAISettingsViewModel, Bool>
  ) {
    let trimmed = MimikTranslationAIAPIKeys.normalize(value)
    guard !trimmed.isEmpty else { return }
    if MimikKeychain.setTranslationAIAPIKey(trimmed, account: account) {
      self[keyPath: hasFlag] = true
    } else {
      lastAPIKeyKeychainSaveFailed = true
    }
  }

  private func providerActionBlockingMessage(requiresFullConfiguration: Bool) -> String? {
    if lastAPIKeyKeychainSaveFailed {
      return "Couldn't save the API key to the Mac Keychain. Quit and reopen Mimik, then try again."
    }
    if requiresFullConfiguration {
      guard MimikTranslationAIPreferences.isConfigured else {
        return TranslationAIError.notConfigured.localizedDescription
      }
    } else {
      guard MimikTranslationAIPreferences.canListModels else {
        return TranslationAIError.notConfigured.localizedDescription
      }
    }
    return nil
  }

  private func refreshAPIKeyPresenceFlags() {
    hasOpenAIAPIKey = MimikTranslationAIPreferences.hasAPIKey(account: "openai.apiKey")
    hasAnthropicAPIKey = MimikTranslationAIPreferences.hasAPIKey(account: "anthropic.apiKey")
    hasCursorAPIKey = MimikTranslationAIPreferences.hasAPIKey(account: "cursor.apiKey")
    hasGeminiAPIKey = MimikTranslationAIPreferences.hasAPIKey(account: "gemini.apiKey")
  }

  private func syncModelSelection(from models: [String]) {
    switch provider {
    case .ollama:
      if !models.contains(ollamaModel), let first = models.first {
        ollamaModel = first
        MimikTranslationAIPreferences.ollamaModel = first
      }
    case .lmStudio:
      if !models.contains(lmStudioModel), let first = models.first {
        lmStudioModel = first
        MimikTranslationAIPreferences.lmStudioModel = first
      }
    case .openAI:
      if !models.contains(openAIModel), let first = models.first {
        openAIModel = first
        MimikTranslationAIPreferences.openAIModel = first
      }
    case .anthropic:
      if !models.contains(anthropicModel), let first = models.first {
        anthropicModel = first
        MimikTranslationAIPreferences.anthropicModel = first
      }
    case .cursor:
      if !models.contains(cursorModel), let first = models.first {
        cursorModel = first
        MimikTranslationAIPreferences.cursorModel = first
      }
    case .gemini:
      if !models.contains(geminiModel), let first = models.first {
        geminiModel = first
        MimikTranslationAIPreferences.geminiModel = first
      }
    }
  }

  private func emptyModelsMessage() -> String {
    switch provider {
    case .ollama:
      return "Ollama responded but returned no models. Pull a model with `ollama pull <name>`."
    case .lmStudio:
      return "LM Studio responded but returned no models. Load a model in LM Studio first."
    case .openAI, .gemini:
      return "No models returned. Check your API key and billing."
    case .anthropic, .cursor:
      return "No models listed. Type a model ID manually."
    }
  }
}
