//
//  ReplcatTranslationAIPreferences.swift
//  Replcat
//

import Foundation

/// App-wide translation AI settings (not per workspace).
enum ReplcatTranslationAIPreferences {
  static let defaultOllamaBaseURL = "http://127.0.0.1:11434"
  static let defaultLMStudioBaseURL = "http://127.0.0.1:1234/v1"
  static let defaultOpenAIBaseURL = "https://api.openai.com/v1"
  static let defaultCursorBaseURL = "https://api.openai.com/v1"
  static let defaultOpenAIModel = "gpt-4o-mini"
  static let defaultAnthropicModel = "claude-sonnet-4-20250514"
  static let defaultCursorModel = "gpt-4o-mini"
  static let defaultGeminiModel = "gemini-2.0-flash"
  static let translationTemperature: Double = 0

  private static let enabledKey = "replcat.translationAI.enabled"
  private static let providerKey = "replcat.translationAI.provider"
  private static let ollamaBaseURLKey = "replcat.translationAI.ollama.baseURL"
  private static let ollamaModelKey = "replcat.translationAI.ollama.model"
  private static let lmStudioBaseURLKey = "replcat.translationAI.lmstudio.baseURL"
  private static let lmStudioModelKey = "replcat.translationAI.lmstudio.model"
  private static let openAIModelKey = "replcat.translationAI.openai.model"
  private static let anthropicModelKey = "replcat.translationAI.anthropic.model"
  private static let cursorModelKey = "replcat.translationAI.cursor.model"
  private static let cursorBaseURLKey = "replcat.translationAI.cursor.baseURL"
  private static let geminiModelKey = "replcat.translationAI.gemini.model"
  private static let cursorAllowsCustomAPIHostKey = "replcat.translationAI.cursor.allowCustomAPIHost"

  enum Provider: String, CaseIterable, Identifiable {
    case ollama
    case lmStudio
    case openAI
    case anthropic
    case cursor
    case gemini

    var id: String { rawValue }

    var displayName: String {
      switch self {
      case .ollama: return "Ollama (local)"
      case .lmStudio: return "LM Studio (local)"
      case .openAI: return "ChatGPT (OpenAI)"
      case .anthropic: return "Claude (Anthropic)"
      case .cursor: return "Cursor"
      case .gemini: return "Gemini (Google)"
      }
    }

    /// Cloud API providers (billable keys, less mature UI).
    var isExperimental: Bool {
      switch self {
      case .ollama, .lmStudio: return false
      case .openAI, .anthropic, .cursor, .gemini: return true
      }
    }

    var settingsPickerLabel: String {
      isExperimental ? "\(displayName) — Experimental" : displayName
    }

    var settingsSectionTitle: String {
      switch self {
      case .ollama: return "Ollama"
      case .lmStudio: return "LM Studio"
      case .openAI: return "ChatGPT"
      case .anthropic: return "Claude"
      case .cursor: return "Cursor"
      case .gemini: return "Gemini"
      }
    }

    /// What leaves the device when this provider is selected (for Settings privacy copy).
    var privacyNotice: String {
      switch self {
      case .ollama:
        return "Strings you translate are sent to your Ollama server (default: this Mac at 127.0.0.1). Nothing goes to Replcat's servers."
      case .lmStudio:
        return "Strings you translate are sent to your local LM Studio server. Nothing goes to Replcat's servers."
      case .openAI:
        return "Strings are sent to OpenAI’s developer API (api.openai.com), not the chatgpt.com app. ChatGPT Plus is a separate product—it does not include API usage. You need a Platform API key and prepaid API credits/billing."
      case .anthropic:
        return "Strings, language codes, and key names are sent to Anthropic (api.anthropic.com) under their terms."
      case .cursor:
        return "Strings, language codes, and key names are sent to the HTTPS API host you configure (approved hosts by default). Custom hosts require an explicit opt-in in Settings."
      case .gemini:
        return "Strings, language codes, and key names are sent to Google (generativelanguage.googleapis.com) under Google's terms."
      }
    }
  }

  static var cursorAllowsCustomAPIHost: Bool {
    get { UserDefaults.standard.bool(forKey: cursorAllowsCustomAPIHostKey) }
    set { UserDefaults.standard.set(newValue, forKey: cursorAllowsCustomAPIHostKey) }
  }


  static var isEnabled: Bool {
    get { UserDefaults.standard.bool(forKey: enabledKey) }
    set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
  }

  static var provider: Provider {
    get {
      guard let raw = UserDefaults.standard.string(forKey: providerKey),
            let value = Provider(rawValue: raw)
      else { return .ollama }
      return value
    }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: providerKey) }
  }

  static var ollamaBaseURL: String {
    get {
      let stored = UserDefaults.standard.string(forKey: ollamaBaseURLKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultOllamaBaseURL : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: ollamaBaseURLKey) }
  }

  static var ollamaModel: String {
    get { UserDefaults.standard.string(forKey: ollamaModelKey) ?? "" }
    set { UserDefaults.standard.set(newValue, forKey: ollamaModelKey) }
  }

  static var lmStudioBaseURL: String {
    get { UserDefaults.standard.string(forKey: lmStudioBaseURLKey) ?? defaultLMStudioBaseURL }
    set { UserDefaults.standard.set(newValue, forKey: lmStudioBaseURLKey) }
  }

  static var lmStudioModel: String {
    get { UserDefaults.standard.string(forKey: lmStudioModelKey) ?? "" }
    set { UserDefaults.standard.set(newValue, forKey: lmStudioModelKey) }
  }

  static var openAIModel: String {
    get {
      let stored = UserDefaults.standard.string(forKey: openAIModelKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultOpenAIModel : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: openAIModelKey) }
  }

  static var anthropicModel: String {
    get {
      let stored = UserDefaults.standard.string(forKey: anthropicModelKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultAnthropicModel : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: anthropicModelKey) }
  }

  static var cursorModel: String {
    get {
      let stored = UserDefaults.standard.string(forKey: cursorModelKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultCursorModel : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: cursorModelKey) }
  }

  static var cursorBaseURL: String {
    get {
      let stored = UserDefaults.standard.string(forKey: cursorBaseURLKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultCursorBaseURL : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: cursorBaseURLKey) }
  }

  static var geminiModel: String {
    get {
      let stored = UserDefaults.standard.string(forKey: geminiModelKey) ?? ""
      let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
      return trimmed.isEmpty ? defaultGeminiModel : trimmed
    }
    set { UserDefaults.standard.set(newValue, forKey: geminiModelKey) }
  }

  /// Enough to call provider list-models APIs from Settings (model name not required yet).
  static var canListModels: Bool {
    guard isEnabled else { return false }
    switch provider {
    case .ollama:
      return normalizedOllamaBaseURL() != nil
    case .lmStudio:
      return normalizedLMStudioBaseURL() != nil
    case .openAI:
      return hasAPIKey(account: "openai.apiKey")
    case .anthropic:
      return hasAPIKey(account: "anthropic.apiKey")
    case .cursor:
      return hasAPIKey(account: "cursor.apiKey") && normalizedCursorBaseURL() != nil
        && (!cursorHostRequiresAllowlistOptIn() || cursorAllowsCustomAPIHost)
    case .gemini:
      return hasAPIKey(account: "gemini.apiKey")
    }
  }

  static var isConfigured: Bool {
    guard isEnabled else { return false }
    switch provider {
    case .ollama:
      return normalizedOllamaBaseURL() != nil
        && !ollamaModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .lmStudio:
      return normalizedLMStudioBaseURL() != nil
        && !lmStudioModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .openAI:
      return hasAPIKey(account: "openai.apiKey")
        && !openAIModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .anthropic:
      return hasAPIKey(account: "anthropic.apiKey")
        && !anthropicModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .cursor:
      return hasAPIKey(account: "cursor.apiKey")
        && normalizedCursorBaseURL() != nil
        && !cursorModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && (!cursorHostRequiresAllowlistOptIn() || cursorAllowsCustomAPIHost)
    case .gemini:
      return hasAPIKey(account: "gemini.apiKey")
        && !geminiModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
  }

  static func hasAPIKey(account: String) -> Bool {
    ReplcatKeychain.translationAIAPIKey(account: account) != nil
  }

  static func normalizedOllamaBaseURL() -> URL? {
    normalizedHTTPBaseURL(ollamaBaseURL, defaultScheme: "http")
  }

  static func normalizedLMStudioBaseURL() -> URL? {
    normalizedHTTPBaseURL(lmStudioBaseURL, defaultScheme: "http")
  }

  static func normalizedOpenAIBaseURL() -> URL? {
    normalizedHTTPBaseURL(defaultOpenAIBaseURL, defaultScheme: "https")
  }

  static func normalizedCursorBaseURL() -> URL? {
    normalizedHTTPBaseURL(cursorBaseURL, defaultScheme: "https")
  }

  private static func cursorHostRequiresAllowlistOptIn() -> Bool {
    guard let url = normalizedHTTPBaseURL(cursorBaseURL, defaultScheme: "https") else {
      return false
    }
    return !TranslationAIOutboundURLPolicy.isKnownCursorHost(url)
  }

  private static func normalizedHTTPBaseURL(
    _ raw: String,
    defaultScheme: String = "https"
  ) -> URL? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    var withScheme = trimmed
    if !withScheme.contains("://") {
      withScheme = "\(defaultScheme)://\(withScheme)"
    }
    guard var components = URLComponents(string: withScheme) else { return nil }
    if components.host == nil { return nil }
    var path = components.path
    while path.hasSuffix("/") { path.removeLast() }
    components.path = path
    return components.url
  }
}
