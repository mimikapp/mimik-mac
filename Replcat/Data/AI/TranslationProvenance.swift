//
//  TranslationProvenance.swift
//  Replcat
//

import Foundation

struct TranslationProvenance: Codable, Sendable {
  let provider: String
  let model: String
  let name: String

  static func ollama(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "ollama", model: model, name: "Ollama")
  }

  static func lmStudio(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "lmstudio", model: model, name: "LM Studio")
  }

  static func openAI(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "openai", model: model, name: "ChatGPT")
  }

  static func anthropic(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "anthropic", model: model, name: "Claude")
  }

  static func cursor(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "cursor", model: model, name: "Cursor")
  }

  static func gemini(model: String) -> TranslationProvenance {
    TranslationProvenance(provider: "gemini", model: model, name: "Gemini")
  }

  func jsonString() -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    guard let data = try? encoder.encode(self),
          let string = String(data: data, encoding: .utf8)
    else { return "{\"name\":\"Ollama\"}" }
    return string
  }
}
