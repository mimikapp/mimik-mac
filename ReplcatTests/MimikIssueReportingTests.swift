//
//  ReplcatIssueReportingTests.swift
//  ReplcatTests
//

import XCTest
@testable import Replcat

final class ReplcatIssueReportingTests: XCTestCase {
  func testBugReportURLUsesRepositoryAndTemplate() {
    let url = ReplcatIssueReporting.newBugReportURL(
      title: "[Bug] Test",
      userDescription: "Steps here",
      crashContext: nil
    )
    XCTAssertNotNil(url)
    XCTAssertEqual(url?.host, "github.com")
    XCTAssertTrue(url?.path.contains("replcatapp/replcat-mac") == true)
    let query = url?.absoluteString ?? ""
    XCTAssertTrue(query.contains("template=bug_report"))
    XCTAssertTrue(query.contains("Steps+here") || query.contains("Steps%20here"))
  }

  func testUncleanExitAloneIsNotReportable() {
    let context = ReplcatCrashContext(
      occurredAt: Date(),
      summary: "Replcat did not shut down cleanly last time.",
      exceptionName: nil,
      reason: nil,
      callStackLines: nil,
      wasUncleanExit: true
    )
    XCTAssertFalse(context.isReportable)
  }

  func testExceptionCrashIsReportable() throws {
    let context = ReplcatCrashContext(
      occurredAt: Date(),
      summary: "Uncaught exception: Test",
      exceptionName: "NSException",
      reason: "boom",
      callStackLines: ["0 Replcat"],
      wasUncleanExit: true
    )
    XCTAssertTrue(context.isReportable)

    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("ReplcatCrashTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let pendingURL = folder.appendingPathComponent("pending-crash.json")
    let data = try JSONEncoder().encode(context)
    try data.write(to: pendingURL)

    let monitor = ReplcatSessionCrashMonitor(fileManager: .default, storageDirectory: folder)
    monitor.activateMainUISessionIfNeeded()

    #if DEBUG
    XCTAssertNil(monitor.consumePromptContext())
    #else
    let prompt = monitor.consumePromptContext()
    XCTAssertNotNil(prompt)
    XCTAssertEqual(prompt?.exceptionName, "NSException")
    #endif

    try? FileManager.default.removeItem(at: folder)
  }

  func testStaleSessionMarkerDoesNotPrompt() throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("ReplcatCrashTests-\(UUID().uuidString)", isDirectory: true)
    let monitor = ReplcatSessionCrashMonitor(fileManager: .default, storageDirectory: folder)

    monitor.activateMainUISessionIfNeeded()
    monitor.activateMainUISessionIfNeeded()

    XCTAssertNil(monitor.consumePromptContext())

    try? FileManager.default.removeItem(at: folder)
  }

  func testCleanExitClearsActiveSession() throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("ReplcatCrashTests-\(UUID().uuidString)", isDirectory: true)
    let monitor = ReplcatSessionCrashMonitor(fileManager: .default, storageDirectory: folder)

    monitor.activateMainUISessionIfNeeded()
    monitor.endSessionCleanly()
    monitor.activateMainUISessionIfNeeded()

    XCTAssertNil(monitor.consumePromptContext())

    try? FileManager.default.removeItem(at: folder)
  }
}