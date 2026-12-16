//
//  ReplcatWorkspaceExportSchema.swift
//  Replcat
//

import Foundation

/// Single source of truth for workspace backup file versioning.
/// Bump `currentVersion` when the on-disk JSON shape changes and add a migration path in import.
enum ReplcatWorkspaceExportSchema {
  /// Version written into every exported file (`schemaVersion` field).
  static let currentVersion = 2

  /// Oldest export version this app can import.
  static let minimumImportableVersion = 1

  /// Identifies the payload inside a `.json` file (alongside `schemaVersion`).
  static let formatIdentifier = "replcat.workspace"

  /// Suggested extension for workspace backups (still JSON; e.g. `MyApp.replcat.json`).
  static let preferredFilenameExtension = "replcat.json"

  /// Legacy single-file repo snapshot (import still supported).
  static let legacyRepositorySnapshotFileName = "workspace.replcat.json"

  /// Root folder inside a workspace Git repository (`replcat/...`).
  static let repositoryDirectoryName = "replcat"

  /// Layout tag stored in `replcat/manifest.json`.
  static let repositoryLayoutSplitV1 = "split-v1"

  static let repositoryManifestFileName = "manifest.json"
  static let repositoryWorkspaceFileName = "workspace.json"
  static let repositoryLanguagesFileName = "languages.json"
  static let repositoryAppsFileName = "apps.json"
  static let repositoryGroupsDirectoryName = "groups"
  static let repositoryKeysDirectoryName = "keys"
  static let repositoryValuesDirectoryName = "values"
}