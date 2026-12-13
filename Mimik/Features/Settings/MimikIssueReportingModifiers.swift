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
      .alert("Mimik quit unexpectedly", isPresented: $showCrashAlert) {
        Button("Report on GitHub") {
          if let pendingCrashContext {
            MimikIssueReporting.openBugReport(
              title: "[Bug] Unexpected quit",
              userDescription: """
              Mimik did not exit normally during my last session.

              What I was doing:
              """,
              crashContext: pendingCrashContext
            )
            MimikSessionCrashMonitor.shared.clearPendingCrashReport()
          }
          pendingCrashContext = nil
        }
        Button("Tell me more…") {
          reportCrashContext = pendingCrashContext
          pendingCrashContext = nil
          showReportSheet = true
        }
        Button("Not Now", role: .cancel) {
          MimikSessionCrashMonitor.shared.clearPendingCrashReport()
          pendingCrashContext = nil
        }
      } message: {
        Text("Would you like to open a bug report on GitHub? Version and crash details can be included automatically.")
      }
      .onAppear {
        MimikSessionCrashMonitor.shared.activateMainUISessionIfNeeded()
        presentCrashPromptIfNeeded()
      }
  }

  private func presentCrashPromptIfNeeded() {
    guard pendingCrashContext == nil, !showCrashAlert else { return }
    if let crash = MimikSessionCrashMonitor.shared.consumePromptContext() {
      pendingCrashContext = crash
      showCrashAlert = true
    }
  }
}

extension View {
  func mimikIssueReporting() -> some View {
    modifier(MimikIssueReportingModifiers())
  }
}