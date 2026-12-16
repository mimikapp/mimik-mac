//
//  TranslationAIResponseSanitizer.swift
//  Replcat
//

import Foundation

enum TranslationAIResponseSanitizer {
  private static let maxSnippetLength = 240

  /// Redacts likely secrets and truncates provider error bodies before UI display.
  static func sanitizeHTTPBody(_ body: String) -> String {
    var text = body.filter { character in
      !character.isNewline
        && !character.unicodeScalars.contains {
          $0.properties.generalCategory == .control
        }
    }
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return "" }

    let patterns = [
      #"sk-[A-Za-z0-9_-]{8,}"#,
      #"AIza[0-9A-Za-z_-]{8,}"#,
      #"(?i)(api[_-]?key|authorization|bearer)\s*[:=]\s*["']?[^"'\s,}]+"#,
    ]
    for pattern in patterns {
      text = text.replacingOccurrences(
        of: pattern,
        with: "[redacted]",
        options: .regularExpression
      )
    }

    if text.count > maxSnippetLength {
      let index = text.index(text.startIndex, offsetBy: maxSnippetLength)
      return String(text[..<index]) + "…"
    }
    return text
  }
}
