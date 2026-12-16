//
//  TermsReviewSheet.swift
//  Replcat
//

import SwiftUI

/// Read-only terms viewer (Settings → About).
struct TermsReviewSheet: View {
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: Padding.md) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Terms of Use")
            .font(.title3.weight(.semibold))
          Text("Version \(ReplcatTerms.currentVersion)")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button("Done") { dismiss() }
          .keyboardShortcut(.cancelAction)
      }

      TermsDocumentScrollArea(
        markdown: ReplcatTerms.markdown,
        maxPanelWidth: 460,
        scrollHeight: 440
      )
    }
    .padding(Padding.lg)
    .frame(width: 500)
    .background(Color(nsColor: .windowBackgroundColor))
  }
}