//
//  MimikIssueReportingModifiers.swift
//  Mimik
//

import SwiftUI

/// Crash prompt on launch and shared “Report an issue” sheet (Help menu / notifications).
struct MimikIssueReportingModifiers: ViewModifier {
  @State private var showReportSheet = false
  @State private var reportCrashContext: MimikCrashContext?
  @State private var showCrashAlert = false
  @State private var pendingCrashContext: MimikCrashContext?

  func body(content: Content) -> some View {
    content
      .sheet(isPresented: $showReportSheet) {
        MimikReportIssueSheet(initialCrashContext: reportCrashContext)
      }
      .onReceive(NotificationCenter.default.publisher(for: .mimikOpenReportIssueSheet)) { _ in
        reportCrashContext = nil
        showReportSheet = true
      }
      .alert("Mimik crashed last session", isPresented: $showCrashAlert) {
        Button("Report on GitHub") {
          if let pendingCrashContext, pendingCrashContext.isReportable {
            MimikIssueReporting.openBugReport(
              title: "[Bug] Crash",
              userDescription: """
              Mimik crashed during my last session.

              What I was doing:
              """,
              crashContext: pendingCrashContext
            )
          }
          MimikSessionCrashMonitor.shared.clearPendingCrashReport()
          pendingCrashContext = nil
        }
        Button("Not Now", role: .cancel) {
          MimikSessionCrashMonitor.shared.clearPendingCrashReport()
          pendingCrashContext = nil
        }
      } message: {
        if let pendingCrashContext, pendingCrashContext.isReportable {
          Text(pendingCrashContext.summary)
        } else {
          Text("")
        }
      }
      .onAppear {
        MimikSessionCrashMonitor.shared.activateMainUISessionIfNeeded()
        presentCrashPromptIfNeeded()
      }
  }

  private func presentCrashPromptIfNeeded() {
    guard pendingCrashContext == nil, !showCrashAlert else { return }
    guard let crash = MimikSessionCrashMonitor.shared.consumePromptContext(),
          crash.isReportable
    else { return }
    pendingCrashContext = crash
    showCrashAlert = true
  }
}

extension View {
  func mimikIssueReporting() -> some View {
    modifier(MimikIssueReportingModifiers())
  }
}