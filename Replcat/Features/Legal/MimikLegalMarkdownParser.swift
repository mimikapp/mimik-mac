//
//  ReplcatLegalMarkdownParser.swift
//  Replcat
//

import Foundation

/// Small subset of Markdown used in bundled legal copy (# / ## / lists / --- / inline bold).
enum ReplcatLegalMarkdownParser {
  enum Block: Equatable {
    case title(String)
    case heading(String)
    case paragraph(String)
    case bullet(String)
    case divider
  }

  static func parse(_ markdown: String) -> [Block] {
    var blocks: [Block] = []
    var paragraphLines: [String] = []

    func flushParagraph() {
      guard !paragraphLines.isEmpty else { return }
      blocks.append(.paragraph(paragraphLines.joined(separator: " ")))
      paragraphLines = []
    }

    for line in markdown.components(separatedBy: .newlines) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.isEmpty {
        flushParagraph()
        continue
      }
      if trimmed == "---" {
        flushParagraph()
        blocks.append(.divider)
        continue
      }
      if trimmed.hasPrefix("# ") {
        flushParagraph()
        blocks.append(.title(String(trimmed.dropFirst(2))))
        continue
      }
      if trimmed.hasPrefix("## ") {
        flushParagraph()
        blocks.append(.heading(String(trimmed.dropFirst(3))))
        continue
      }
      if trimmed.hasPrefix("- ") {
        flushParagraph()
        blocks.append(.bullet(String(trimmed.dropFirst(2))))
        continue
      }
      paragraphLines.append(trimmed)
    }
    flushParagraph()
    return blocks
  }
}