//
//  TranslationAIError.swift
//  Replcat
//

import Foundation

enum TranslationAIError: LocalizedError {
  case notConfigured
  case emptySourceText
  case emptyModelResponse
  case invalidBaseURL(String)
  case httpStatus(Int, body: String, providerName: String)
  case transport(Error, providerName: String)
  case decodingFailed(String)
  case blockedOutboundURL(String, host: String?)

  private static func notConfiguredMessage() -> String {
    let prefs = ReplcatTranslationAIPreferences.self
    guard prefs.isEnabled else {
      return "Turn on Translation AI above, then finish provider setup."
    }
    switch prefs.provider {
    case .ollama:
      if prefs.normalizedOllamaBaseURL() == nil {
        return "Enter a valid Ollama base URL (for example http://127.0.0.1:11434)."
      }
      if prefs.ollamaModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Choose a model (Load models or type a model name), then try Test connection."
      }
    case .lmStudio:
      if prefs.normalizedLMStudioBaseURL() == nil {
        return "Enter a valid LM Studio base URL (for example http://127.0.0.1:1234/v1)."
      }
      if prefs.lmStudioModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Choose a loaded model or type the LM Studio model identifier."
      }
    case .openAI:
      if !prefs.hasAPIKey(account: "openai.apiKey") {
        return "Add your OpenAI API key, then load or enter a model."
      }
      if prefs.openAIModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Choose a model, then try Test connection."
      }
    case .anthropic:
      if !prefs.hasAPIKey(account: "anthropic.apiKey") {
        return "Add your Anthropic API key and model ID."
      }
      if prefs.anthropicModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Enter a Claude model ID, then try Test connection."
      }
    case .cursor:
      if !prefs.hasAPIKey(account: "cursor.apiKey") {
        return "Add your Cursor API key."
      }
      if prefs.normalizedCursorBaseURL() == nil {
        return "Enter a valid HTTPS API base URL."
      }
      if prefs.cursorModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Enter a model ID, then try Test connection."
      }
    case .gemini:
      if !prefs.hasAPIKey(account: "gemini.apiKey") {
        return "Add your Gemini API key, then load or enter a model."
      }
      if prefs.geminiModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return "Choose a model, then try Test connection."
      }
    }
    return "Finish provider setup in Translation AI Settings."
  }

  private static func httpStatusMessage(code: Int, body: String, providerName: String) -> String {
    if code == 401, ReplcatTranslationAIPreferences.provider == .openAI {
      let detail = openAIErrorMessage(from: body)
        .map { TranslationAIResponseSanitizer.sanitizeHTTPBody($0) }
      var message =
        "OpenAI rejected this API key or account has no API credits. ChatGPT Plus does not cover the API—use platform.openai.com with billing enabled. Paste only the sk-… key, not “Bearer …”."
      if let detail, !detail.isEmpty {
        message += " OpenAI says: \(detail)"
      }
      return message
    }

    let snippet = TranslationAIResponseSanitizer.sanitizeHTTPBody(body)
    if snippet.isEmpty {
      return "\(providerName) request failed (HTTP \(code))."
    }
    return "\(providerName) request failed (HTTP \(code)): \(snippet)"
  }

  private static func openAIErrorMessage(from body: String) -> String? {
    guard let data = body.data(using: .utf8) else { return nil }
    struct Envelope: Decodable {
      struct Err: Decodable { let message: String }
      let error: Err
    }
    return (try? JSONDecoder().decode(Envelope.self, from: data))?.error.message
  }

  var errorDescription: String? {
    switch self {
    case .notConfigured:
      return Self.notConfiguredMessage()
    case .emptySourceText:
      return "Add a default-language translation first, then run AI translate."
    case .emptyModelResponse:
      return "The model returned an empty translation. Try again or pick another model."
    case .invalidBaseURL(let providerName):
      return "\(providerName) base URL is invalid."
    case .httpStatus(let code, let body, let providerName):
      return Self.httpStatusMessage(code: code, body: body, providerName: providerName)
    case .transport(let error, let providerName):
      return "Couldn't reach \(providerName): \(error.localizedDescription)"
    case .decodingFailed(let providerName):
      return "Couldn't read the \(providerName) response."
    case .blockedOutboundURL(let providerName, let host):
      if let host {
        return "\(providerName) blocked request to “\(host)”. Use an approved API host or enable custom hosts in Settings."
      }
      return "\(providerName) blocked an outbound request to an unsupported host."
    }
  }
}
