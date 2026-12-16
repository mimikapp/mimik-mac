//
//  TranslationAIOutboundURLPolicy.swift
//  Replcat
//

import Foundation

enum TranslationAIOutboundURLPolicy {
  private static let knownCursorHosts: Set<String> = [
    "api.openai.com",
    "api2.cursor.sh",
  ]

  static func validate(_ url: URL, for provider: ReplcatTranslationAIPreferences.Provider) throws {
    guard let scheme = url.scheme?.lowercased() else {
      throw TranslationAIError.blockedOutboundURL(provider.displayName, host: url.host)
    }

    switch provider {
    case .ollama, .lmStudio:
      let loopbackHosts: Set<String> = ["127.0.0.1", "localhost", "::1", "[::1]"]
      let host = url.host?.lowercased()
      guard scheme == "https" || (scheme == "http" && host.map(loopbackHosts.contains) == true) else {
        throw TranslationAIError.blockedOutboundURL(provider.displayName, host: url.host)
      }
      guard url.host != nil else {
        throw TranslationAIError.blockedOutboundURL(provider.displayName, host: nil)
      }
    case .openAI, .anthropic, .gemini, .cursor:
      guard scheme == "https" else {
        throw TranslationAIError.blockedOutboundURL(provider.displayName, host: url.host)
      }
      guard let host = url.host?.lowercased() else {
        throw TranslationAIError.blockedOutboundURL(provider.displayName, host: nil)
      }
      switch provider {
      case .openAI:
        guard host == "api.openai.com" else {
          throw TranslationAIError.blockedOutboundURL(provider.displayName, host: host)
        }
      case .anthropic:
        guard host == "api.anthropic.com" else {
          throw TranslationAIError.blockedOutboundURL(provider.displayName, host: host)
        }
      case .gemini:
        guard host == "generativelanguage.googleapis.com" else {
          throw TranslationAIError.blockedOutboundURL(provider.displayName, host: host)
        }
      case .cursor:
        if knownCursorHosts.contains(host) { return }
        guard ReplcatTranslationAIPreferences.cursorAllowsCustomAPIHost else {
          throw TranslationAIError.blockedOutboundURL(provider.displayName, host: host)
        }
      default:
        break
      }
    }
  }

  static func isKnownCursorHost(_ url: URL) -> Bool {
    guard let host = url.host?.lowercased() else { return false }
    return knownCursorHosts.contains(host)
  }
}
