//
//  TranslationAIClientRouter.swift
//  Replcat
//

import Foundation

/// Dispatches to the provider selected in app settings (fresh client per call).
final class TranslationAIClientRouter: TranslationAIClient, @unchecked Sendable {
  func listModels() async throws -> [String] {
    try await client().listModels()
  }

  func translate(_ request: TranslationAIRequest) async throws -> String {
    try await client().translate(request)
  }

  private func client() -> TranslationAIClient {
    switch ReplcatTranslationAIPreferences.provider {
    case .ollama:
      return OllamaTranslationAIClient()
    case .lmStudio:
      return OpenAICompatibleTranslationAIClient(profile: .lmStudio)
    case .openAI:
      return OpenAICompatibleTranslationAIClient(profile: .openAI)
    case .anthropic:
      return AnthropicTranslationAIClient()
    case .cursor:
      return OpenAICompatibleTranslationAIClient(profile: .cursor)
    case .gemini:
      return GeminiTranslationAIClient()
    }
  }
}
