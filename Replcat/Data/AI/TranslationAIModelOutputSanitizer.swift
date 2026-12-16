//
//  TranslationAIModelOutputSanitizer.swift
//  Replcat
//

import Foundation

enum TranslationAIModelOutputSanitizer {
  static func sanitize(_ raw: String) -> String {
    var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.hasPrefix("```") {
      let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
      if lines.count >= 2 {
        let inner = lines.dropFirst().drop(while: { $0.isEmpty })
        if let last = inner.last, last.hasPrefix("```") {
          text = inner.dropLast().joined(separator: "\n")
        } else {
          text = inner.joined(separator: "\n")
        }
      }
    }
    if text.hasPrefix("\""), text.hasSuffix("\""), text.count >= 2 {
      text = String(text.dropFirst().dropLast())
    }
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}