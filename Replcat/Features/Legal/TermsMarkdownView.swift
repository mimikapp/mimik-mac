//
//  TermsMarkdownView.swift
//  Replcat
//

import SwiftUI

/// Renders bundled legal markdown in a narrow, readable column (like a doc page).
struct TermsMarkdownView: View {
  var markdown: String
  /// Maximum width of the text column; extra horizontal space stays as margin.
  var readableWidth: CGFloat = 440

  private var blocks: [ReplcatLegalMarkdownParser.Block] {
    ReplcatLegalMarkdownParser.parse(markdown)
  }

  var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      HStack(alignment: .top, spacing: 0) {
        Spacer(minLength: Padding.md)

        VStack(alignment: .leading, spacing: Padding.md) {
          ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
            blockView(block)
          }
        }
        .frame(maxWidth: readableWidth, alignment: .leading)

        Spacer(minLength: Padding.md)
      }
      .padding(.vertical, Padding.lg)
    }
  }

  @ViewBuilder
  private func blockView(_ block: ReplcatLegalMarkdownParser.Block) -> some View {
    switch block {
    case .title(let text):
      inlineMarkdownText(text)
        .font(.title2.weight(.semibold))
        .padding(.bottom, Padding.xs)

    case .heading(let text):
      inlineMarkdownText(text)
        .font(.headline)
        .padding(.top, Padding.xs)

    case .paragraph(let text):
      inlineMarkdownText(text)
        .font(.body)
        .lineSpacing(4)
        .foregroundStyle(.primary)

    case .bullet(let text):
      HStack(alignment: .firstTextBaseline, spacing: Padding.sm) {
        Text("•")
          .font(.body.weight(.semibold))
          .alignmentGuide(.firstTextBaseline) { d in d[.bottom] }
        inlineMarkdownText(text)
          .font(.body)
          .lineSpacing(4)
      }

    case .divider:
      Divider()
        .padding(.vertical, Padding.xs)
    }
  }

  @ViewBuilder
  private func inlineMarkdownText(_ source: String) -> some View {
    if let attributed = try? AttributedString(
      markdown: source,
      options: AttributedString.MarkdownParsingOptions(
        interpretedSyntax: .inlineOnlyPreservingWhitespace
      )
    ) {
      Text(attributed)
        .textSelection(.enabled)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    } else {
      Text(source)
        .textSelection(.enabled)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

/// Scrollable markdown inside the shared rounded panel chrome.
struct TermsDocumentScrollArea: View {
  var markdown: String
  var maxPanelWidth: CGFloat = 520
  var scrollHeight: CGFloat = 380

  var body: some View {
    TermsMarkdownView(markdown: markdown, readableWidth: maxPanelWidth - 48)
      .frame(height: scrollHeight)
      .frame(maxWidth: maxPanelWidth)
      .background {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(Color(nsColor: .controlBackgroundColor))
      }
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
          .allowsHitTesting(false)
      }
  }
}

/// Terms card with header, scroll body, and footer.
struct TermsDocumentPanel<Header: View, Footer: View>: View {
  var maxPanelWidth: CGFloat = 520
  var scrollHeight: CGFloat = 380
  @ViewBuilder var header: () -> Header
  @ViewBuilder var footer: () -> Footer
  var markdown: String

  var body: some View {
    VStack(alignment: .leading, spacing: Padding.md) {
      header()

      TermsDocumentScrollArea(
        markdown: markdown,
        maxPanelWidth: maxPanelWidth,
        scrollHeight: scrollHeight
      )

      footer()
    }
    .frame(maxWidth: maxPanelWidth)
    .padding(Padding.lg)
    .background {
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .fill(Color(nsColor: .windowBackgroundColor))
    }
    .overlay {
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        .allowsHitTesting(false)
    }
    .shadow(color: .black.opacity(0.06), radius: 20, y: 8)
    .allowsHitTesting(true)
  }
}