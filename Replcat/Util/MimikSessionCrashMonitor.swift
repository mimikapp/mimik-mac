//
//  ReplcatSessionCrashMonitor.swift
//  Replcat
//

import Foundation

/// Detects unclean shutdowns and records uncaught `NSException` details for GitHub issue prefill.
final class ReplcatSessionCrashMonitor: @unchecked Sendable {
  static let shared = ReplcatSessionCrashMonitor()

  private let fileManager: FileManager
  private let storageDirectory: URL
  private let pendingCrashURL: URL
  private let lock = NSLock()
  private var handlersInstalled = false
  private var pendingPromptContext: ReplcatCrashContext?
  private var mainUISessionStarted = false

  init(fileManager: FileManager = .default, storageDirectory: URL? = nil) {
    self.fileManager = fileManager
    if let storageDirectory {
      self.storageDirectory = storageDirectory
    } else {
      let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
      let bundleID = Bundle.main.bundleIdentifier ?? "Replcat"
      self.storageDirectory = base.appendingPathComponent(bundleID, isDirectory: true)
    }
    pendingCrashURL = self.storageDirectory.appendingPathComponent("pending-crash.json")
  }

  func installHandlersIfNeeded() {
    lock.lock()
    defer { lock.unlock() }
    guard !handlersInstalled else { return }
    handlersInstalled = true

    NSSetUncaughtExceptionHandler { exception in
      ReplcatSessionCrashMonitor.shared.recordUncaughtException(exception)
    }
  }

  /// Call when the user reaches the main app (after terms).
  func activateMainUISessionIfNeeded() {
    lock.lock()
    if mainUISessionStarted {
      lock.unlock()
      return
    }
    mainUISessionStarted = true
    lock.unlock()

    try? fileManager.createDirectory(at: storageDirectory, withIntermediateDirectories: true)

    let pending: ReplcatCrashContext?
    if ReplcatRuntimeEnvironment.shouldSuppressAutomaticCrashPrompts {
      clearPendingCrashReport()
      pending = nil
    } else if let saved = loadPendingCrash(), saved.isReportable {
      pending = saved
    } else {
      clearPendingCrashReport()
      pending = nil
    }

    lock.lock()
    pendingPromptContext = pending
    lock.unlock()
  }

  func consumePromptContext() -> ReplcatCrashContext? {
    lock.lock()
    defer { lock.unlock() }
    guard let value = pendingPromptContext, value.isReportable else {
      pendingPromptContext = nil
      return nil
    }
    pendingPromptContext = nil
    return value
  }

  func endSessionCleanly() {
    // Crash details are persisted by the exception handler; there is no
    // separate lifecycle marker to clean up.
  }

  func clearPendingCrashReport() {
    lock.lock()
    defer { lock.unlock() }
    try? fileManager.removeItem(at: pendingCrashURL)
  }

  // MARK: - Internal

  private func recordUncaughtException(_ exception: NSException) {
    let context = ReplcatCrashContext(
      occurredAt: Date(),
      summary: "Uncaught exception: \(exception.name.rawValue)",
      exceptionName: exception.name.rawValue,
      reason: exception.reason,
      callStackLines: exception.callStackSymbols,
      wasUncleanExit: true
    )
    persistPendingCrash(context)
  }

  private func persistPendingCrash(_ context: ReplcatCrashContext) {
    guard context.isReportable else { return }
    lock.lock()
    defer { lock.unlock() }
    try? fileManager.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
    guard let data = try? JSONEncoder().encode(context) else { return }
    try? data.write(to: pendingCrashURL, options: .atomic)
  }

  private func loadPendingCrash() -> ReplcatCrashContext? {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: pendingCrashURL),
          let context = try? JSONDecoder().decode(ReplcatCrashContext.self, from: data)
    else {
      return nil
    }
    return context
  }

}
