//
//  ReplcatIssueReportingModifiers.swift
//  Replcat
//

import SwiftUI

/// Crash prompt on launch and shared “Report an issue” sheet (Help menu / notifications).
struct ReplcatIssueReportingModifiers: ViewModifier {
  @State private var showReportSheet = false
  @State private var reportCrashContext: ReplcatCrashContext?
  @State private var showCrashAlert = false
  @State private var pendingCrashContext: ReplcatCrashContext?

  func body(content: Content) -> some View {
    content
      .sheet(isPresented: $showReportSheet) {
        ReplcatReportIssueSheet(initialCrashContext: reportCrashContext)
      }
      .onReceive(NotificationCenter.default.publisher(for: .replcatOpenReportIssueSheet)) { _ in
        reportCrashContext = nil
        showReportSheet = true
      }
      .alert("Replcat crashed last session", isPresented: $showCrashAlert) {
        Button("Report on GitHub") {
          if let pendingCrashContext, pendingCrashContext.isReportable {
            ReplcatIssueReporting.openBugReport(
              title: "[Bug] Crash",
              userDescription: """
              Replcat crashed during my last session.

              What I was doing:
              """,
              crashContext: pendingCrashContext
            )
          }
          ReplcatSessionCrashMonitor.shared.clearPendingCrashReport()
          pendingCrashContext = nil
        }
        Button("Not Now", role: .cancel) {
          ReplcatSessionCrashMonitor.shared.clearPendingCrashReport()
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
        ReplcatSessionCrashMonitor.shared.activateMainUISessionIfNeeded()
        presentCrashPromptIfNeeded()
      }
  }

  private func presentCrashPromptIfNeeded() {
    guard pendingCrashContext == nil, !showCrashAlert else { return }
    guard let crash = ReplcatSessionCrashMonitor.shared.consumePromptContext(),
          crash.isReportable
    else { return }
    pendingCrashContext = crash
    showCrashAlert = true
  }
}

extension View {
  func replcatIssueReporting() -> some View {
    modifier(ReplcatIssueReportingModifiers())
  }
}