//
//  MimikIssueReportingTests.swift
//  MimikTests
//

import XCTest
@testable import Mimik

final class MimikIssueReportingTests: XCTestCase {
  func testBugReportURLUsesRepositoryAndTemplate() {
    let url = MimikIssueReporting.newBugReportURL(
      title: "[Bug] Test",
      userDescription: "Steps here",
      crashContext: nil
    )
    XCTAssertNotNil(url)
    XCTAssertEqual(url?.host, "github.com")
    XCTAssertTrue(url?.path.contains("mimikapp/mimik-mac") == true)
    let query = url?.absoluteString ?? ""
    XCTAssertTrue(query.contains("template=bug_report"))
    XCTAssertTrue(query.contains("Steps+here") || query.contains("Steps%20here"))
  }

  func testUncleanExitAloneIsNotReportable() {
    let context = MimikCrashContext(
      occurredAt: Date(),
      summary: "Mimik did not shut down cleanly last time.",
      exceptionName: nil,
      reason: nil,
      callStackLines: nil,
      wasUncleanExit: true
    )
    XCTAssertFalse(context.isReportable)
  }

  func testExceptionCrashIsReportable() throws {
    let context = MimikCrashContext(
      occurredAt: Date(),
      summary: "Uncaught exception: Test",
      exceptionName: "NSException",
      reason: "boom",
      callStackLines: ["0 Mimik"],
      wasUncleanExit: true
    )
    XCTAssertTrue(context.isReportable)

    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("MimikCrashTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let pendingURL = folder.appendingPathComponent("pending-crash.json")
    let data = try JSONEncoder().encode(context)
    try data.write(to: pendingURL)

    let monitor = MimikSessionCrashMonitor(fileManager: .default, storageDirectory: folder)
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
      .appendingPathComponent("MimikCrashTests-\(UUID().uuidString)", isDirectory: true)
    let monitor = MimikSessionCrashMonitor(fileManager: .default, storageDirectory: folder)

    monitor.activateMainUISessionIfNeeded()
    monitor.activateMainUISessionIfNeeded()

    XCTAssertNil(monitor.consumePromptContext())

    try? FileManager.default.removeItem(at: folder)
  }

  func testCleanExitClearsActiveSession() throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("MimikCrashTests-\(UUID().uuidString)", isDirectory: true)
    let monitor = MimikSessionCrashMonitor(fileManager: .default, storageDirectory: folder)

    monitor.activateMainUISessionIfNeeded()
    monitor.endSessionCleanly()
    monitor.activateMainUISessionIfNeeded()

    XCTAssertNil(monitor.consumePromptContext())

    try? FileManager.default.removeItem(at: folder)
  }
}