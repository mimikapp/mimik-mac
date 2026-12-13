//
//  AnthropicTranslationAIClient.swift
//  Mimik
//

import Foundation

final class AnthropicTranslationAIClient: TranslationAIClient, @unchecked Sendable {
  private static let providerName = "Claude"
  private static let models = [
    "claude-sonnet-4-20250514",
    "claude-3-5-haiku-latest",
    "claude-3-5-sonnet-latest",
  ]

  private let session: URLSession

  init(session: URLSession = .shared) {
    self.session = session
  }

  func listModels() async throws -> [String] {
    _ = try apiKey()
    return Self.models
  }

  func translate(_ request: TranslationAIRequest) async throws -> String {
    let trimmedSource = request.sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedSource.isEmpty else { throw TranslationAIError.emptySourceText }

    let model = MimikTranslationAIPreferences.anthropicModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw TranslationAIError.notConfigured }

    let url = URL(string: "https://api.anthropic.com/v1/messages")!
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    urlRequest.setValue(try apiKey(), forHTTPHeaderField: "x-api-key")
    urlRequest.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

    let body = AnthropicMessagesRequest(
      model: model,
      max_tokens: 1024,
      temperature: MimikTranslationAIPreferences.translationTemperature,
      system: TranslationAIPromptBuilder.systemPrompt(),
      messages: [
        .init(role: "user", content: TranslationAIPromptBuilder.userPrompt(for: request)),
      ]
    )
    urlRequest.httpBody = try JSONEncoder().encode(body)

    let data = try await TranslationAIHTTPClient.data(
      for: urlRequest,
      provider: .anthropic,
      session: session
    )
    let decoded = try JSONDecoder().decode(AnthropicMessagesResponse.self, from: data)
    let text = TranslationAIModelOutputSanitizer.sanitize(decoded.primaryText)
    guard !text.isEmpty else { throw TranslationAIError.emptyModelResponse }
    return text
  }

  private func apiKey() throws -> String {
    guard let key = MimikKeychain.get(account: "anthropic.apiKey")?
      .trimmingCharacters(in: .whitespacesAndNewlines),
      !key.isEmpty
    else { throw TranslationAIError.notConfigured }
    return key
  }
}

private struct AnthropicMessagesRequest: Encodable {
  struct Message: Encodable {
    let role: String
    let content: String
  }

  let model: String
  let max_tokens: Int
  let temperature: Double
  let system: String
  let messages: [Message]
}

private struct AnthropicMessagesResponse: Decodable {
  struct Block: Decodable {
    let type: String
    let text: String?
  }

  let content: [Block]

  var primaryText: String {
    content.first(where: { $0.type == "text" })?.text ?? ""
  }
}