//
//  AppVersion.swift
//  Replcat
//

import Foundation

/// Reads marketing version / build from the app bundle (Xcode `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`).
enum AppVersion {
  static var marketing: String {
    (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? "0"
  }

  static var build: String {
    (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? "0"
  }

  static var bundleIdentifier: String {
    (Bundle.main.bundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Marketing version and build number, e.g. `0.1 (42)`.
  static var fullVersionString: String {
    "\(marketing) (\(build))"
  }

  static var displayString: String {
    "Version \(fullVersionString)"
  }

  static var macOSVersionString: String {
    let version = ProcessInfo.processInfo.operatingSystemVersion
    return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
  }
}