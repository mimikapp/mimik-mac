//
//  MimikTranslationAIAPIKeys.swift
//  Mimik
//

import Foundation

enum MimikTranslationAIAPIKeys {
  /// Trims whitespace and strips a pasted `Bearer ` prefix so auth headers aren't doubled.
  static func normalize(_ raw: String) -> String {
    var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    while value.lowercased().hasPrefix("bearer ") {
      value = String(value.dropFirst("bearer ".count))
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    if value.count >= 2 {
      let first = value.first!
      let last = value.last!
      if (first == "\"" && last == "\"") || (first == "'" && last == "'") {
        value = String(value.dropFirst().dropLast())
          .trimmingCharacters(in: .whitespacesAndNewlines)
      }
    }
    return value
  }
}

extension MimikKeychain {
  @discardableResult
  static func setTranslationAIAPIKey(_ value: String, account: String) -> Bool {
    set(MimikTranslationAIAPIKeys.normalize(value), account: account)
  }

  static func translationAIAPIKey(account: String) -> String? {
    guard let stored = get(account: account) else { return nil }
    let normalized = MimikTranslationAIAPIKeys.normalize(stored)
    return normalized.isEmpty ? nil : normalized
  }
}