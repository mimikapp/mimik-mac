//
//  ReplcatIssueReporting.swift
//  Replcat
//

import AppKit
import Foundation

struct ReplcatCrashContext: Codable, Equatable, Sendable {
  var occurredAt: Date
  var summary: String
  var exceptionName: String?
  var reason: String?
  var callStackLines: [String]?
  var wasUncleanExit: Bool

  /// True when a GitHub prefill would add more than generic “unclean quit” text.
  var isReportable: Bool {
    if let exceptionName, !exceptionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return true
    }
    if let reason, !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return true
    }
    if let callStackLines, callStackLines.contains(where: { !$0.isEmpty }) {
      return true
    }
    return false
  }
}

enum ReplcatIssueReporting {
  static let bugIssueTemplate = "bug_report.md"

  static func newBugReportURL(
    title: String,
    userDescription: String,
    crashContext: ReplcatCrashContext? = nil
  ) -> URL? {
    var components = URLComponents()
    components.scheme = "https"
    components.host = "github.com"
    components.path = "/\(ReplcatGitHubDistribution.repository)/issues/new"
    components.queryItems = [
      URLQueryItem(name: "template", value: bugIssueTemplate),
      URLQueryItem(name: "title", value: title),
      URLQueryItem(name: "body", value: issueBody(userDescription: userDescription, crashContext: crashContext)),
    ]
    return components.url
  }

  static func openBugReport(
    title: String = defaultTitle,
    userDescription: String,
    crashContext: ReplcatCrashContext? = nil
  ) {
    guard let url = newBugReportURL(
      title: title,
      userDescription: userDescription,
      crashContext: crashContext
    ) else {
      return
    }
    NSWorkspace.shared.open(url)
  }

  static var defaultTitle: String {
    "[Bug] "
  }

  static func issueBody(userDescription: String, crashContext: ReplcatCrashContext?) -> String {
    var sections: [String] = []
    let trimmed = userDescription.trimmingCharacters(in: .whitespacesAndNewlines)
    sections.append(
      """
      #### Describe the bug

      \(trimmed.isEmpty ? "_Add what you were doing and what went wrong._" : trimmed)
      """
    )
    sections.append(
      """
      #### Environment

      \(standardDiagnosticsMarkdown())
      """
    )
    if let crashContext {
      sections.append(crashDetailMarkdown(crashContext))
    }
    return sections.joined(separator: "\n\n")
  }

  static func standardDiagnosticsMarkdown() -> String {
    """
    - Replcat version: `\(AppVersion.fullVersionString)`
    - Bundle ID: `\(AppVersion.bundleIdentifier)`
    - macOS: `\(AppVersion.macOSVersionString)`
    - Locale: `\(Locale.current.identifier)`
    """
  }

  private static func crashDetailMarkdown(_ context: ReplcatCrashContext) -> String {
    var lines = [
      "#### Crash / unexpected quit",
      "",
      "- When: `\(iso8601(context.occurredAt))`",
      "- Summary: \(context.summary)",
    ]
    if let exceptionName = context.exceptionName {
      lines.append("- Exception: `\(exceptionName)`")
    }
    if let reason = context.reason, !reason.isEmpty {
      lines.append("- Reason: \(reason)")
    }
    if context.wasUncleanExit {
      lines.append("- Previous session ended without a clean shutdown.")
    }
    if let stack = context.callStackLines, !stack.isEmpty {
      lines.append("")
      lines.append("<details>")
      lines.append("<summary>Stack trace</summary>")
      lines.append("")
      lines.append("```")
      lines.append(contentsOf: stack.prefix(40))
      lines.append("```")
      lines.append("</details>")
    }
    return lines.joined(separator: "\n")
  }

  private static func iso8601(_ date: Date) -> String {
    ISO8601DateFormatter().string(from: date)
  }
}

extension Notification.Name {
  static let replcatOpenReportIssueSheet = Notification.Name("replcatOpenReportIssueSheet")
}