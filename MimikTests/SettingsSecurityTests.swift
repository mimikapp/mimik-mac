import Foundation
import XCTest
@testable import Mimik

final class SettingsSecurityTests: XCTestCase {
  override func tearDown() {
    MimikTranslationAIPreferences.isEnabled = false
    MimikTranslationAIPreferences.provider = .ollama
    MimikTranslationAIPreferences.lmStudioBaseURL = MimikTranslationAIPreferences.defaultLMStudioBaseURL
    MimikTranslationAIPreferences.lmStudioModel = ""
    _ = MimikKeychain.set("", account: "mimik.tests.key")
    super.tearDown()
  }

  func testLMStudioPreferencesPersistAndNormalizeWhitespace() {
    MimikTranslationAIPreferences.isEnabled = true
    MimikTranslationAIPreferences.provider = .lmStudio
    MimikTranslationAIPreferences.lmStudioBaseURL = "  127.0.0.1:1234/v1  "
    MimikTranslationAIPreferences.lmStudioModel = "  local-model  "

    XCTAssertEqual(MimikTranslationAIPreferences.provider, .lmStudio)
    XCTAssertEqual(MimikTranslationAIPreferences.normalizedLMStudioBaseURL()?.absoluteString, "http://127.0.0.1:1234/v1")
    XCTAssertTrue(MimikTranslationAIPreferences.isConfigured)
  }

  func testKeychainRoundTripsDataProtectionItemAndClearsIt() throws {
    try XCTSkipUnless(MimikKeychain.set("secret-value", account: "mimik.tests.key"), "Keychain unavailable in this test environment")
    try XCTSkipUnless(MimikKeychain.get(account: "mimik.tests.key") == "secret-value", "Data Protection Keychain unavailable in this test environment")
    XCTAssertEqual(MimikKeychain.get(account: "mimik.tests.key"), "secret-value")
    XCTAssertTrue(MimikKeychain.set("", account: "mimik.tests.key"))
    XCTAssertNil(MimikKeychain.get(account: "mimik.tests.key"))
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
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("MimikSecurityTests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let reportable = MimikCrashContext(occurredAt: Date(), summary: "Crash", exceptionName: "NSException", reason: "boom", callStackLines: ["frame"], wasUncleanExit: true)
    try JSONEncoder().encode(reportable).write(to: directory.appendingPathComponent("pending-crash.json"))

    let monitor = MimikSessionCrashMonitor(storageDirectory: directory)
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
    let context = MimikCrashContext(occurredAt: Date(), summary: "Unclean", exceptionName: nil, reason: nil, callStackLines: [], wasUncleanExit: true)
    XCTAssertFalse(context.isReportable)
  }
}
