//
//  TranslationAISettingsViewModel.swift
//  Replcat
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
  var provider: ReplcatTranslationAIPreferences.Provider = .ollama
  var ollamaBaseURL: String = ReplcatTranslationAIPreferences.defaultOllamaBaseURL
  var ollamaModel: String = ""
  var lmStudioBaseURL: String = ReplcatTranslationAIPreferences.defaultLMStudioBaseURL
  var lmStudioModel: String = ""
  var openAIModel: String = ReplcatTranslationAIPreferences.defaultOpenAIModel
  var anthropicModel: String = ReplcatTranslationAIPreferences.defaultAnthropicModel
  var cursorModel: String = ReplcatTranslationAIPreferences.defaultCursorModel
  var cursorBaseURL: String = ReplcatTranslationAIPreferences.defaultCursorBaseURL
  var geminiModel: String = ReplcatTranslationAIPreferences.defaultGeminiModel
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
    isEnabled = ReplcatTranslationAIPreferences.isEnabled
    provider = ReplcatTranslationAIPreferences.provider
    ollamaBaseURL = ReplcatTranslationAIPreferences.ollamaBaseURL
    ollamaModel = ReplcatTranslationAIPreferences.ollamaModel
    lmStudioBaseURL = ReplcatTranslationAIPreferences.lmStudioBaseURL
    lmStudioModel = ReplcatTranslationAIPreferences.lmStudioModel
    openAIModel = ReplcatTranslationAIPreferences.openAIModel
    anthropicModel = ReplcatTranslationAIPreferences.anthropicModel
    cursorModel = ReplcatTranslationAIPreferences.cursorModel
    cursorBaseURL = ReplcatTranslationAIPreferences.cursorBaseURL
    geminiModel = ReplcatTranslationAIPreferences.geminiModel
    cursorAllowsCustomAPIHost = ReplcatTranslationAIPreferences.cursorAllowsCustomAPIHost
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
    ReplcatTranslationAIPreferences.isEnabled = isEnabled
    ReplcatTranslationAIPreferences.provider = provider
    ReplcatTranslationAIPreferences.ollamaBaseURL = ollamaBaseURL
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.ollamaModel = ollamaModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.lmStudioBaseURL = lmStudioBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.lmStudioModel = lmStudioModel.trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.openAIModel = openAIModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.anthropicModel = anthropicModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.cursorModel = cursorModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.cursorBaseURL = cursorBaseURL
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.geminiModel = geminiModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatTranslationAIPreferences.cursorAllowsCustomAPIHost = cursorAllowsCustomAPIHost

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
    _ = ReplcatKeychain.set("", account: account)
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
    guard let url = ReplcatTranslationAIPreferences.normalizedCursorBaseURL() else { return false }
    return !TranslationAIOutboundURLPolicy.isKnownCursorHost(url)
  }

  private func persistAPIKeyIfNeeded(
    _ value: String,
    account: String,
    hasFlag: ReferenceWritableKeyPath<TranslationAISettingsViewModel, Bool>
  ) {
    let trimmed = ReplcatTranslationAIAPIKeys.normalize(value)
    guard !trimmed.isEmpty else { return }
    if ReplcatKeychain.setTranslationAIAPIKey(trimmed, account: account) {
      self[keyPath: hasFlag] = true
    } else {
      lastAPIKeyKeychainSaveFailed = true
    }
  }

  private func providerActionBlockingMessage(requiresFullConfiguration: Bool) -> String? {
    if lastAPIKeyKeychainSaveFailed {
      return "Couldn't save the API key to the Mac Keychain. Quit and reopen Replcat, then try again."
    }
    if requiresFullConfiguration {
      guard ReplcatTranslationAIPreferences.isConfigured else {
        return TranslationAIError.notConfigured.localizedDescription
      }
    } else {
      guard ReplcatTranslationAIPreferences.canListModels else {
        return TranslationAIError.notConfigured.localizedDescription
      }
    }
    return nil
  }

  private func refreshAPIKeyPresenceFlags() {
    hasOpenAIAPIKey = ReplcatTranslationAIPreferences.hasAPIKey(account: "openai.apiKey")
    hasAnthropicAPIKey = ReplcatTranslationAIPreferences.hasAPIKey(account: "anthropic.apiKey")
    hasCursorAPIKey = ReplcatTranslationAIPreferences.hasAPIKey(account: "cursor.apiKey")
    hasGeminiAPIKey = ReplcatTranslationAIPreferences.hasAPIKey(account: "gemini.apiKey")
  }

  private func syncModelSelection(from models: [String]) {
    switch provider {
    case .ollama:
      if !models.contains(ollamaModel), let first = models.first {
        ollamaModel = first
        ReplcatTranslationAIPreferences.ollamaModel = first
      }
    case .lmStudio:
      if !models.contains(lmStudioModel), let first = models.first {
        lmStudioModel = first
        ReplcatTranslationAIPreferences.lmStudioModel = first
      }
    case .openAI:
      if !models.contains(openAIModel), let first = models.first {
        openAIModel = first
        ReplcatTranslationAIPreferences.openAIModel = first
      }
    case .anthropic:
      if !models.contains(anthropicModel), let first = models.first {
        anthropicModel = first
        ReplcatTranslationAIPreferences.anthropicModel = first
      }
    case .cursor:
      if !models.contains(cursorModel), let first = models.first {
        cursorModel = first
        ReplcatTranslationAIPreferences.cursorModel = first
      }
    case .gemini:
      if !models.contains(geminiModel), let first = models.first {
        geminiModel = first
        ReplcatTranslationAIPreferences.geminiModel = first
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
