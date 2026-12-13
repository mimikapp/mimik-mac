//
//  AppTranslationImportModels.swift
//  Mimik
//

import Foundation

enum AppTranslationImportResolution: String, CaseIterable, Identifiable {
  case keepLocal
  case useImported

  var id: String { rawValue }

  var label: String {
    switch self {
    case .keepLocal: return "Keep in app"
    case .useImported: return "Use imported"
    }
  }
}

enum AppTranslationImportTargetStatus: Equatable {
  case newValue
  case unchanged
  case conflict
}

struct AppTranslationImportAppOption: Identifiable, Equatable {
  let id: UUID
  let name: String
}

struct AppTranslationImportTarget: Identifiable, Equatable {
  let appId: UUID
  let appName: String
  let localValue: String
  let status: AppTranslationImportTargetStatus
  var isSelected: Bool
  var resolution: AppTranslationImportResolution

  var id: UUID { appId }
}

struct AppTranslationImportRow: Identifiable, Equatable {
  let id: String
  let displayPath: String
  let keyId: UUID?
  let importedValue: String
  var appTargets: [AppTranslationImportTarget]

  var isUnmatched: Bool { keyId == nil }

  init(
    pathSegments: [String],
    keyId: UUID?,
    importedValue: String,
    appTargets: [AppTranslationImportTarget] = []
  ) {
    self.id = AppTranslationPathing.dotPath(pathSegments)
    self.displayPath = AppTranslationPathing.displayPath(pathSegments)
    self.keyId = keyId
    self.importedValue = importedValue
    self.appTargets = appTargets
  }
}

struct AppTranslationImportPlan: Equatable {
  let workspaceId: UUID
  let lang: String
  let format: TranslationExportFormat
  var apps: [AppTranslationImportAppOption]
  var rows: [AppTranslationImportRow]

  func shouldApply(_ target: AppTranslationImportTarget) -> Bool {
    guard target.isSelected else { return false }
    switch target.status {
    case .newValue: return true
    case .conflict: return target.resolution == .useImported
    case .unchanged: return false
    }
  }

  var applyCount: Int {
    rows.reduce(0) { partial, row in
      partial + row.appTargets.filter { shouldApply($0) }.count
    }
  }

  var newTargetCount: Int {
    rows.flatMap(\.appTargets).filter { $0.status == .newValue }.count
  }

  var conflictTargetCount: Int {
    rows.flatMap(\.appTargets).filter { $0.status == .conflict }.count
  }

  var unchangedTargetCount: Int {
    rows.flatMap(\.appTargets).filter { $0.status == .unchanged }.count
  }

  var unmatchedCount: Int { rows.filter(\.isUnmatched).count }

  mutating func setAppEnabled(_ appId: UUID, enabled: Bool) {
    for rowIndex in rows.indices {
      for targetIndex in rows[rowIndex].appTargets.indices
        where rows[rowIndex].appTargets[targetIndex].appId == appId {
        rows[rowIndex].appTargets[targetIndex].isSelected = enabled
      }
    }
  }

  func isAppEnabled(_ appId: UUID) -> Bool {
    let targets = rows.flatMap(\.appTargets).filter { $0.appId == appId }
    guard !targets.isEmpty else { return false }
    return targets.allSatisfy(\.isSelected)
  }

  mutating func applyBulkConflictResolution(_ resolution: AppTranslationImportResolution) {
    for rowIndex in rows.indices {
      for targetIndex in rows[rowIndex].appTargets.indices {
        if rows[rowIndex].appTargets[targetIndex].status == .conflict {
          rows[rowIndex].appTargets[targetIndex].resolution = resolution
        }
      }
    }
  }
}

enum AppTranslationImportError: LocalizedError {
  case invalidFile(String)
  case emptyFile

  var errorDescription: String? {
    switch self {
    case .invalidFile(let detail): return detail
    case .emptyFile: return "The file doesn't contain any translations."
    }
  }
}