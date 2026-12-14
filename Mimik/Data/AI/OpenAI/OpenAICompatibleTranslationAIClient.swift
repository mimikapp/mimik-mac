//
//  OpenAICompatibleTranslationAIClient.swift
//  Mimik
//

import Foundation

/// OpenAI Chat Completions API (and compatible gateways such as Cursor).
final class OpenAICompatibleTranslationAIClient: TranslationAIClient, @unchecked Sendable {
  enum Profile: Equatable {
    case openAI
    case lmStudio
    case cursor

    var providerName: String {
      switch self {
      case .openAI: return "ChatGPT"
      case .lmStudio: return "LM Studio"
      case .cursor: return "Cursor"
      }
    }

    var keychainAccount: String {
      switch self {
      case .openAI: return "openai.apiKey"
      case .lmStudio: return ""
      case .cursor: return "cursor.apiKey"
      }
    }

    var provider: MimikTranslationAIPreferences.Provider {
      switch self {
      case .openAI: return .openAI
      case .lmStudio: return .lmStudio
      case .cursor: return .cursor
      }
    }

    func model() -> String {
      switch self {
      case .openAI: return MimikTranslationAIPreferences.openAIModel
      case .lmStudio: return MimikTranslationAIPreferences.lmStudioModel
      case .cursor: return MimikTranslationAIPreferences.cursorModel
      }
    }

    func baseURL() throws -> URL {
      let url: URL?
      switch self {
      case .openAI:
        url = MimikTranslationAIPreferences.normalizedOpenAIBaseURL()
      case .lmStudio:
        url = MimikTranslationAIPreferences.normalizedLMStudioBaseURL()
      case .cursor:
        url = MimikTranslationAIPreferences.normalizedCursorBaseURL()
      }
      guard let url else { throw TranslationAIError.invalidBaseURL(providerName) }
      return url
    }
  }

  private let profile: Profile
  private let session: URLSession

  init(profile: Profile, session: URLSession = .shared) {
    self.profile = profile
    self.session = session
  }

  func listModels() async throws -> [String] {
    let base = try profile.baseURL()
    let url = base.appendingPathComponent("models")
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    try attachAuth(to: &request)

    let data = try await TranslationAIHTTPClient.data(
      for: request,
      provider: profile.provider,
      session: session
    )
    let decoded = try JSONDecoder().decode(OpenAIModelsResponse.self, from: data)
    return decoded.data
      .map(\.id)
      .sorted()
  }

  func translate(_ request: TranslationAIRequest) async throws -> String {
    let trimmedSource = request.sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedSource.isEmpty else { throw TranslationAIError.emptySourceText }

    let model = profile.model().trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw TranslationAIError.notConfigured }

    let base = try profile.baseURL()
    let url = base.appendingPathComponent("chat/completions")
    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    try attachAuth(to: &urlRequest)

    let body = OpenAIChatRequest(
      model: model,
      temperature: MimikTranslationAIPreferences.translationTemperature,
      messages: [
        .init(role: "system", content: TranslationAIPromptBuilder.systemPrompt()),
        .init(role: "user", content: TranslationAIPromptBuilder.userPrompt(for: request)),
      ]
    )
    urlRequest.httpBody = try JSONEncoder().encode(body)

    let data = try await TranslationAIHTTPClient.data(
      for: urlRequest,
      provider: profile.provider,
      session: session
    )
    let decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
    let text = TranslationAIModelOutputSanitizer.sanitize(
      decoded.choices.first?.message.content ?? ""
    )
    guard !text.isEmpty else { throw TranslationAIError.emptyModelResponse }
    return text
  }

  private func attachAuth(to request: inout URLRequest) throws {
    guard profile != .lmStudio else { return }
    guard let key = MimikKeychain.get(account: profile.keychainAccount)?
      .trimmingCharacters(in: .whitespacesAndNewlines),
      !key.isEmpty
    else {
      throw TranslationAIError.notConfigured
    }
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
  }
}

private struct OpenAIModelsResponse: Decodable {
  struct Model: Decodable { let id: String }
  let data: [Model]
}

private struct OpenAIChatRequest: Encodable {
  struct Message: Encodable {
    let role: String
    let content: String
  }

  let model: String
  let temperature: Double
  let messages: [Message]
}

private struct OpenAIChatResponse: Decodable {
  struct Choice: Decodable {
    struct Message: Decodable { let content: String }
    let message: Message
  }

  let choices: [Choice]
}
