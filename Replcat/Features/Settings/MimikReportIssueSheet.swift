//
//  ReplcatReportIssueSheet.swift
//  Replcat
//

import SwiftUI

struct ReplcatReportIssueSheet: View {
  @Environment(\.dismiss) private var dismiss

  var initialCrashContext: ReplcatCrashContext?
  @State private var issueTitle: String
  @State private var userDescription: String

  init(initialCrashContext: ReplcatCrashContext? = nil) {
    self.initialCrashContext = initialCrashContext
    if let initialCrashContext {
      _issueTitle = State(initialValue: "[Bug] Crash on \(Self.shortDate(initialCrashContext.occurredAt))")
      _userDescription = State(
        initialValue: """
        Replcat quit unexpectedly or showed an error.

        What I was doing:
        """
      )
    } else {
      _issueTitle = State(initialValue: ReplcatIssueReporting.defaultTitle)
      _userDescription = State(initialValue: "")
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Report an issue on GitHub")
        .font(.title2.bold())

      Text("Your report opens in the browser with version and system details filled in. Sign in to GitHub to submit.")
        .font(.caption)
        .foregroundStyle(.secondary)

      TextField("Issue title", text: $issueTitle)

      Text("What happened?")
        .font(.headline)
      TextEditor(text: $userDescription)
        .font(.body)
        .frame(minHeight: 120)
        .border(Color.secondary.opacity(0.2))

      if initialCrashContext != nil {
        Text("Crash diagnostics from the last failure will be attached automatically.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) {
          dismiss()
        }
        Button("Open GitHub Issue") {
          submit()
        }
        .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 480)
  }

  private func submit() {
    let title = issueTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatIssueReporting.openBugReport(
      title: title.isEmpty ? ReplcatIssueReporting.defaultTitle : title,
      userDescription: userDescription,
      crashContext: initialCrashContext
    )
    if initialCrashContext != nil {
      ReplcatSessionCrashMonitor.shared.clearPendingCrashReport()
    }
    dismiss()
  }

  private static func shortDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter.string(from: date)
  }
}

#Preview {
  ReplcatReportIssueSheet()
}