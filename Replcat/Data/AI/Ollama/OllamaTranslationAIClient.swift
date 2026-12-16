//
//  OllamaTranslationAIClient.swift
//  Replcat
//

import Foundation

final class OllamaTranslationAIClient: TranslationAIClient, @unchecked Sendable {
  private let session: URLSession

  init(session: URLSession = .shared) {
    self.session = session
  }

  func listModels() async throws -> [String] {
    let base = try baseURL()
    let url = base.appendingPathComponent("api/tags")
    let data = try await TranslationAIHTTPClient.data(
      for: URLRequest(url: url),
      provider: .ollama,
      session: session
    )
    let decoded = try JSONDecoder().decode(OllamaTagsResponse.self, from: data)
    return decoded.models.map(\.name).sorted()
  }

  func translate(_ request: TranslationAIRequest) async throws -> String {
    let trimmedSource = request.sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedSource.isEmpty else { throw TranslationAIError.emptySourceText }

    let model = ReplcatTranslationAIPreferences.ollamaModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw TranslationAIError.notConfigured }

    let base = try baseURL()
    let url = base.appendingPathComponent("api/chat")
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

    let body = OllamaChatRequest(
      model: model,
      stream: false,
      messages: [
        .init(role: "system", content: TranslationAIPromptBuilder.systemPrompt()),
        .init(role: "user", content: TranslationAIPromptBuilder.userPrompt(for: request)),
      ],
      options: .init(temperature: ReplcatTranslationAIPreferences.translationTemperature)
    )
    urlRequest.httpBody = try JSONEncoder().encode(body)

    let data = try await TranslationAIHTTPClient.data(
      for: urlRequest,
      provider: .ollama,
      session: session
    )
    let decoded = try JSONDecoder().decode(OllamaChatResponse.self, from: data)
    let text = TranslationAIModelOutputSanitizer.sanitize(decoded.message.content)
    guard !text.isEmpty else { throw TranslationAIError.emptyModelResponse }
    return text
  }

  private func baseURL() throws -> URL {
    guard let url = ReplcatTranslationAIPreferences.normalizedOllamaBaseURL() else {
      throw TranslationAIError.invalidBaseURL("Ollama")
    }
    return url
  }

}