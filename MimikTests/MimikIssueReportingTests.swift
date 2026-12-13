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

  func testUncleanExitDetectedAfterMainUISession() throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("MimikCrashTests-\(UUID().uuidString)", isDirectory: true)
    let monitor = MimikSessionCrashMonitor(fileManager: .default, storageDirectory: folder)

    monitor.activateMainUISessionIfNeeded()
    monitor.activateMainUISessionIfNeeded()

    let prompt = monitor.consumePromptContext()
    XCTAssertNotNil(prompt)
    XCTAssertTrue(prompt?.wasUncleanExit == true)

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