//
//  TranslationAIError.swift
//  Mimik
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

  var errorDescription: String? {
    switch self {
    case .notConfigured:
      return "Turn on Translation AI in Mimik Settings and finish provider setup."
    case .emptySourceText:
      return "Add a default-language translation first, then run AI translate."
    case .emptyModelResponse:
      return "The model returned an empty translation. Try again or pick another model."
    case .invalidBaseURL(let providerName):
      return "\(providerName) base URL is invalid."
    case .httpStatus(let code, let body, let providerName):
      let snippet = TranslationAIResponseSanitizer.sanitizeHTTPBody(body)
      if snippet.isEmpty {
        return "\(providerName) request failed (HTTP \(code))."
      }
      return "\(providerName) request failed (HTTP \(code)): \(snippet)"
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