//
//  GeminiTranslationAIClient.swift
//  Mimik
//

import Foundation

final class GeminiTranslationAIClient: TranslationAIClient, @unchecked Sendable {
  private static let providerName = "Gemini"
  private static let apiRoot = URL(string: "https://generativelanguage.googleapis.com/v1beta")!

  private let session: URLSession

  init(session: URLSession = .shared) {
    self.session = session
  }

  func listModels() async throws -> [String] {
    let url = Self.apiRoot.appendingPathComponent("models")
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    try attachAPIKey(to: &request)

    let data = try await TranslationAIHTTPClient.data(
      for: request,
      provider: .gemini,
      session: session
    )
    let decoded = try JSONDecoder().decode(GeminiModelsResponse.self, from: data)
    return decoded.models
      .filter { $0.supportedGenerationMethods?.contains("generateContent") == true }
      .compactMap { Self.shortModelName(from: $0.name) }
      .sorted()
  }

  func translate(_ request: TranslationAIRequest) async throws -> String {
    let trimmedSource = request.sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedSource.isEmpty else { throw TranslationAIError.emptySourceText }

    let model = MimikTranslationAIPreferences.geminiModel
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw TranslationAIError.notConfigured }

    let modelId = Self.shortModelName(from: model) ?? model
    let url = Self.apiRoot.appendingPathComponent("models/\(modelId):generateContent")
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    try attachAPIKey(to: &urlRequest)

    let body = GeminiGenerateRequest(
      system_instruction: .init(
        parts: [.init(text: TranslationAIPromptBuilder.systemPrompt())]
      ),
      contents: [
        .init(
          role: "user",
          parts: [.init(text: TranslationAIPromptBuilder.userPrompt(for: request))]
        ),
      ],
      generationConfig: .init(temperature: MimikTranslationAIPreferences.translationTemperature)
    )
    urlRequest.httpBody = try JSONEncoder().encode(body)

    let data = try await TranslationAIHTTPClient.data(
      for: urlRequest,
      provider: .gemini,
      session: session
    )
    let decoded = try JSONDecoder().decode(GeminiGenerateResponse.self, from: data)
    let raw = decoded.candidates?.first?.content.parts.compactMap(\.text).joined() ?? ""
    let text = TranslationAIModelOutputSanitizer.sanitize(raw)
    guard !text.isEmpty else { throw TranslationAIError.emptyModelResponse }
    return text
  }

  private func attachAPIKey(to request: inout URLRequest) throws {
    guard let key = MimikKeychain.get(account: "gemini.apiKey")?
      .trimmingCharacters(in: .whitespacesAndNewlines),
      !key.isEmpty
    else { throw TranslationAIError.notConfigured }
    request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
  }

  private static func shortModelName(from resourceName: String) -> String? {
    let trimmed = resourceName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    if trimmed.hasPrefix("models/") {
      return String(trimmed.dropFirst("models/".count))
    }
    return trimmed
  }
}

private struct GeminiModelsResponse: Decodable {
  struct Model: Decodable {
    let name: String
    let supportedGenerationMethods: [String]?
  }

  let models: [Model]
}

private struct GeminiGenerateRequest: Encodable {
  struct Part: Encodable { let text: String }
  struct Content: Encodable {
    let role: String
    let parts: [Part]
  }
  struct SystemInstruction: Encodable {
    let parts: [Part]
  }
  struct GenerationConfig: Encodable {
    let temperature: Double
  }

  let system_instruction: SystemInstruction
  let contents: [Content]
  let generationConfig: GenerationConfig
}

private struct GeminiGenerateResponse: Decodable {
  struct Candidate: Decodable {
    struct Content: Decodable {
      struct Part: Decodable { let text: String? }
      let parts: [Part]
    }
    let content: Content
  }

  let candidates: [Candidate]?
}