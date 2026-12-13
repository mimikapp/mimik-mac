//
//  MimikAppDelegate.swift
//  Mimik
//

import AppKit

/// Keeps Mimik to one main window: activating the app (Dock, Spotlight,
/// Launchpad, etc.) focuses the existing window instead of opening another.
final class MimikAppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    MimikSessionCrashMonitor.shared.installHandlersIfNeeded()
    MimikSessionCrashMonitor.shared.beginSession()
  }

  func applicationWillTerminate(_ notification: Notification) {
    MimikSessionCrashMonitor.shared.endSessionCleanly()
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    focusMainWindow(on: sender)
    return true
  }

  func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
    focusMainWindow(on: sender)
    return false
  }

  private func focusMainWindow(on app: NSApplication) {
    let main =
      app.windows.first(where: \.canBecomeMain)
      ?? app.windows.first
    main?.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
  }
}