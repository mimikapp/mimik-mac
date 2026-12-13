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

enum AppTranslationImportRowKind: String {
  case newValue
  case unchanged
  case conflict
  case unmatched
}

struct AppTranslationImportRow: Identifiable {
  let id: String
  let displayPath: String
  let keyId: UUID?
  let kind: AppTranslationImportRowKind
  let localValue: String?
  let importedValue: String
  var resolution: AppTranslationImportResolution

  init(
    pathSegments: [String],
    keyId: UUID?,
    kind: AppTranslationImportRowKind,
    localValue: String?,
    importedValue: String,
    resolution: AppTranslationImportResolution = .keepLocal
  ) {
    self.id = AppTranslationPathing.dotPath(pathSegments)
    self.displayPath = AppTranslationPathing.displayPath(pathSegments)
    self.keyId = keyId
    self.kind = kind
    self.localValue = localValue
    self.importedValue = importedValue
    self.resolution = resolution
  }
}

struct AppTranslationImportPlan {
  let workspaceId: UUID
  let appId: UUID
  let lang: String
  let format: TranslationExportFormat
  var rows: [AppTranslationImportRow]

  var newCount: Int { rows.filter { $0.kind == .newValue }.count }
  var conflictCount: Int { rows.filter { $0.kind == .conflict }.count }
  var unchangedCount: Int { rows.filter { $0.kind == .unchanged }.count }
  var unmatchedCount: Int { rows.filter { $0.kind == .unmatched }.count }

  var applyCount: Int {
    rows.filter { row in
      switch row.kind {
      case .newValue: return true
      case .conflict: return row.resolution == .useImported
      case .unchanged, .unmatched: return false
      }
    }.count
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