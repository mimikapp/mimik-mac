//
//  TermsMarkdownView.swift
//  Mimik
//

import SwiftUI

/// Renders bundled legal markdown in a narrow, readable column (like a doc page).
struct TermsMarkdownView: View {
  var markdown: String
  /// Maximum width of the text column; extra horizontal space stays as margin.
  var readableWidth: CGFloat = 440

  var body: some View {
    ScrollView(.vertical, showsIndicators: true) {
      HStack(alignment: .top, spacing: 0) {
        Spacer(minLength: Padding.md)

        Group {
          if let attributed = try? AttributedString(
            markdown: markdown,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
          ) {
            Text(attributed)
          } else {
            Text(markdown)
          }
        }
        .font(.system(.body))
        .lineSpacing(5)
        .textSelection(.enabled)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: readableWidth, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)

        Spacer(minLength: Padding.md)
      }
      .padding(.vertical, Padding.lg)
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
    }
    .shadow(color: .black.opacity(0.06), radius: 20, y: 8)
  }
}