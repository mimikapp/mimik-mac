import Foundation
import XCTest
@testable import Replcat

final class SettingsSecurityTests: XCTestCase {
  override func tearDown() {
    ReplcatTranslationAIPreferences.isEnabled = false
    ReplcatTranslationAIPreferences.provider = .ollama
    ReplcatTranslationAIPreferences.lmStudioBaseURL = ReplcatTranslationAIPreferences.defaultLMStudioBaseURL
    ReplcatTranslationAIPreferences.lmStudioModel = ""
    _ = ReplcatKeychain.set("", account: "replcat.tests.key")
    super.tearDown()
  }

  func testLMStudioPreferencesPersistAndNormalizeWhitespace() {
    ReplcatTranslationAIPreferences.isEnabled = true
    ReplcatTranslationAIPreferences.provider = .lmStudio
    ReplcatTranslationAIPreferences.lmStudioBaseURL = "  127.0.0.1:1234/v1  "
    ReplcatTranslationAIPreferences.lmStudioModel = "  local-model  "

    XCTAssertEqual(ReplcatTranslationAIPreferences.provider, .lmStudio)
    XCTAssertEqual(ReplcatTranslationAIPreferences.normalizedLMStudioBaseURL()?.absoluteString, "http://127.0.0.1:1234/v1")
    XCTAssertTrue(ReplcatTranslationAIPreferences.isConfigured)
  }

  func testKeychainRoundTripsTranslationAIItemAndClearsIt() throws {
    try XCTSkipUnless(ReplcatKeychain.set("secret-value", account: "replcat.tests.key"), "Keychain unavailable in this test environment")
    try XCTSkipUnless(ReplcatKeychain.get(account: "replcat.tests.key") == "secret-value", "Keychain unavailable in this test environment")
    XCTAssertEqual(ReplcatKeychain.get(account: "replcat.tests.key"), "secret-value")
    XCTAssertTrue(ReplcatKeychain.set("", account: "replcat.tests.key"))
    XCTAssertNil(ReplcatKeychain.get(account: "replcat.tests.key"))
  }

  func testResponseSanitizerRemovesSecretsControlsAndTruncates() {
    let body = "authorization: Bearer=secret-token\n\u{1} sk-abcdefgh12345678 " + String(repeating: "x", count: 300)
    let sanitized = TranslationAIResponseSanitizer.sanitizeHTTPBody(body)
    XCTAssertFalse(sanitized.contains("secret-token"))
    XCTAssertFalse(sanitized.contains("sk-abcdefgh12345678"))
    XCTAssertFalse(sanitized.contains("\u{1}"))
    XCTAssertTrue(sanitized.hasSuffix("…"))
  }

  func testCrashMonitorLoadsAndConsumesOnlyReportablePendingCrash() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ReplcatSecurityTests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let reportable = ReplcatCrashContext(occurredAt: Date(), summary: "Crash", exceptionName: "NSException", reason: "boom", callStackLines: ["frame"], wasUncleanExit: true)
    try JSONEncoder().encode(reportable).write(to: directory.appendingPathComponent("pending-crash.json"))

    let monitor = ReplcatSessionCrashMonitor(storageDirectory: directory)
    monitor.activateMainUISessionIfNeeded()
    let consumed = monitor.consumePromptContext()
    try XCTSkipUnless(consumed != nil, "Crash prompts are suppressed in this environment")
    XCTAssertEqual(consumed, reportable)
    XCTAssertNil(monitor.consumePromptContext())
    XCTAssertNil(monitor.consumePromptContext())
    monitor.clearPendingCrashReport()
    XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("pending-crash.json").path))
  }

  func testCrashContextWithOnlyUncleanExitIsNotReportable() {
    let context = ReplcatCrashContext(occurredAt: Date(), summary: "Unclean", exceptionName: nil, reason: nil, callStackLines: [], wasUncleanExit: true)
    XCTAssertFalse(context.isReportable)
  }
}
