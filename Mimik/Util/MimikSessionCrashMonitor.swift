//
//  MimikSessionCrashMonitor.swift
//  Mimik
//

import Foundation

/// Detects unclean shutdowns and records uncaught `NSException` details for GitHub issue prefill.
final class MimikSessionCrashMonitor: @unchecked Sendable {
  static let shared = MimikSessionCrashMonitor()

  private let fileManager: FileManager
  private let storageDirectory: URL
  private let activeSessionURL: URL
  private let pendingCrashURL: URL
  private let lock = NSLock()
  private var handlersInstalled = false
  private var pendingPromptContext: MimikCrashContext?
  private var mainUISessionStarted = false

  init(fileManager: FileManager = .default, storageDirectory: URL? = nil) {
    self.fileManager = fileManager
    if let storageDirectory {
      self.storageDirectory = storageDirectory
    } else {
      let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
      let bundleID = Bundle.main.bundleIdentifier ?? "Mimik"
      self.storageDirectory = base.appendingPathComponent(bundleID, isDirectory: true)
    }
    activeSessionURL = self.storageDirectory.appendingPathComponent("session-active.json")
    pendingCrashURL = self.storageDirectory.appendingPathComponent("pending-crash.json")
  }

  func installHandlersIfNeeded() {
    lock.lock()
    defer { lock.unlock() }
    guard !handlersInstalled else { return }
    handlersInstalled = true

    NSSetUncaughtExceptionHandler { exception in
      MimikSessionCrashMonitor.shared.recordUncaughtException(exception)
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

    removeStaleActiveSessionMarker()

    let pending: MimikCrashContext?
    if MimikRuntimeEnvironment.shouldSuppressAutomaticCrashPrompts {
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
    writeActiveSessionMarker(mainUIActive: true)
  }

  func consumePromptContext() -> MimikCrashContext? {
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
    lock.lock()
    defer { lock.unlock() }
    try? fileManager.removeItem(at: activeSessionURL)
  }

  func clearPendingCrashReport() {
    lock.lock()
    defer { lock.unlock() }
    try? fileManager.removeItem(at: pendingCrashURL)
  }

  // MARK: - Internal

  /// Previous run left a session marker (debugger stop, force quit, etc.) — discard quietly.
  private func removeStaleActiveSessionMarker() {
    guard fileManager.fileExists(atPath: activeSessionURL.path) else { return }
    try? fileManager.removeItem(at: activeSessionURL)
  }

  private func recordUncaughtException(_ exception: NSException) {
    let context = MimikCrashContext(
      occurredAt: Date(),
      summary: "Uncaught exception: \(exception.name.rawValue)",
      exceptionName: exception.name.rawValue,
      reason: exception.reason,
      callStackLines: exception.callStackSymbols,
      wasUncleanExit: true
    )
    persistPendingCrash(context)
  }

  private func persistPendingCrash(_ context: MimikCrashContext) {
    guard context.isReportable else { return }
    lock.lock()
    defer { lock.unlock() }
    try? fileManager.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
    guard let data = try? JSONEncoder().encode(context) else { return }
    try? data.write(to: pendingCrashURL, options: .atomic)
  }

  private func loadPendingCrash() -> MimikCrashContext? {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: pendingCrashURL),
          let context = try? JSONDecoder().decode(MimikCrashContext.self, from: data)
    else {
      return nil
    }
    return context
  }

  private struct ActiveSession: Codable {
    let pid: Int32
    let startedAt: Date
    var mainUIActive: Bool = false
  }

  private func writeActiveSessionMarker(mainUIActive: Bool) {
    let session = ActiveSession(
      pid: ProcessInfo.processInfo.processIdentifier,
      startedAt: Date(),
      mainUIActive: mainUIActive
    )
    guard let data = try? JSONEncoder().encode(session) else { return }
    try? data.write(to: activeSessionURL, options: .atomic)
  }
}