//
//  TermsOfUseScreen.swift
//  Mimik
//

import AppKit
import SwiftUI

/// Shown on first launch (or when terms version changes) until the user agrees.
struct TermsOfUseScreen: View {
  let onAccept: () -> Void

  @State private var agreed = false

  var body: some View {
    ZStack {
      Color(nsColor: .windowBackgroundColor)
        .overlay {
          Color.primary.opacity(0.03)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)

      TermsDocumentPanel(
        maxPanelWidth: 520,
        scrollHeight: 400,
        header: { acceptanceHeader },
        footer: { acceptanceFooter },
        markdown: MimikTerms.markdown
      )
      .padding(Padding.xxl)
    }
    .frame(minWidth: 600, minHeight: 560)
  }

  private var acceptanceHeader: some View {
    VStack(alignment: .leading, spacing: Padding.xs) {
      Text("Terms of Use")
        .font(.title2.weight(.semibold))
      Text("Version \(MimikTerms.currentVersion) · Please review before continuing")
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var acceptanceFooter: some View {
    VStack(alignment: .leading, spacing: Padding.md) {
      Button {
        agreed.toggle()
      } label: {
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: agreed ? "checkmark.square.fill" : "square")
            .imageScale(.medium)
          Text("I have read and agree to the Terms of Use")
            .font(.callout)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      HStack {
        Button("Quit Mimik") {
          NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut(.cancelAction)

        Spacer()

        Button("Continue") {
          MimikTermsPreferences.acceptCurrentTerms()
          onAccept()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!agreed)
      }
    }
  }
}

#Preview {
  TermsOfUseScreen(onAccept: {})
}