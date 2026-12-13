//
//  ImportAppTranslationsUsecase.swift
//  Mimik
//

import Foundation

class ImportAppTranslationsUsecase {
  private let repo: WSTranslationRepo
  private let valueUsecase: TranslationValueUsecase

  private static let importProvenance = "{\"source\":\"file-import\"}"

  init(repo: WSTranslationRepo, valueUsecase: TranslationValueUsecase) {
    self.repo = repo
    self.valueUsecase = valueUsecase
  }

  func prepare(
    workspaceId: UUID,
    appId: UUID,
    lang: String,
    format: TranslationExportFormat,
    content: String
  ) async throws -> AppTranslationImportPlan {
    let parsed = try parse(content: content, format: format)
    guard !parsed.isEmpty else { throw AppTranslationImportError.emptyFile }

    async let keysTask = repo.fetchKeysByWorkspaceId(workspaceId: workspaceId)
    async let groupsTask = repo.fetchAllGroups(workspaceId: workspaceId)
    let (allKeys, allGroups) = try await (keysTask, groupsTask)

    let groupsById = Dictionary(uniqueKeysWithValues: allGroups.map { ($0.id, $0) })
    let includedKeys = allKeys.filter { !$0.excludedApps.contains(appId) }
    let index = PathIndex(keys: includedKeys, groupsById: groupsById)

    let values = try await repo.fetchValues(forKeyIds: includedKeys.map(\.id))
      .filter { $0.lang == lang }
    let effectiveByKeyId = Self.effectiveValues(
      values: values,
      appId: appId,
      keyIds: includedKeys.map(\.id)
    )

    var rows: [AppTranslationImportRow] = []
    for entry in parsed {
      let key = index.key(forPath: entry.path, format: format)
      guard let key else {
        rows.append(
          AppTranslationImportRow(
            pathSegments: entry.path,
            keyId: nil,
            kind: .unmatched,
            localValue: nil,
            importedValue: entry.value
          )
        )
        continue
      }

      let local = effectiveByKeyId[key.id]
      let trimmedImport = entry.value
      if let local, !local.isEmpty {
        if local == trimmedImport {
          rows.append(
            AppTranslationImportRow(
              pathSegments: entry.path,
              keyId: key.id,
              kind: .unchanged,
              localValue: local,
              importedValue: trimmedImport
            )
          )
        } else {
          rows.append(
            AppTranslationImportRow(
              pathSegments: entry.path,
              keyId: key.id,
              kind: .conflict,
              localValue: local,
              importedValue: trimmedImport,
              resolution: .keepLocal
            )
          )
        }
      } else {
        rows.append(
          AppTranslationImportRow(
            pathSegments: entry.path,
            keyId: key.id,
            kind: .newValue,
            localValue: local,
            importedValue: trimmedImport
          )
        )
      }
    }

    rows.sort { $0.displayPath.localizedCaseInsensitiveCompare($1.displayPath) == .orderedAscending }
    return AppTranslationImportPlan(
      workspaceId: workspaceId,
      appId: appId,
      lang: lang,
      format: format,
      rows: rows
    )
  }

  func apply(_ plan: AppTranslationImportPlan) async throws -> Int {
    let values = try await repo.fetchValues(
      forKeyIds: plan.rows.compactMap(\.keyId)
    ).filter { $0.lang == plan.lang }

    var applied = 0
    for row in plan.rows {
      guard let keyId = row.keyId else { continue }
      let shouldWrite: Bool
      let value: String
      switch row.kind {
      case .newValue:
        shouldWrite = true
        value = row.importedValue
      case .conflict where row.resolution == .useImported:
        shouldWrite = true
        value = row.importedValue
      default:
        continue
      }

      let appIdForSave = Self.storageAppId(
        keyId: keyId,
        lang: plan.lang,
        appId: plan.appId,
        values: values
      )
      _ = try await valueUsecase.save(
        keyId: keyId,
        lang: plan.lang,
        value: value,
        translatedBy: Self.importProvenance,
        appId: appIdForSave
      )
      applied += 1
    }
    return applied
  }

  // MARK: - Parsing

  private func parse(
    content: String,
    format: TranslationExportFormat
  ) throws -> [(path: [String], value: String)] {
    switch format {
    case .json:
      return try Self.parseJSON(content)
    case .strings:
      return try Self.parseAppleStrings(content)
    case .xml:
      return try Self.parseAndroidXML(content)
    }
  }

  private static func parseJSON(_ content: String) throws -> [(path: [String], value: String)] {
    guard let data = content.data(using: .utf8),
          let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    else {
      throw AppTranslationImportError.invalidFile("Couldn't read JSON. Check the file format.")
    }
    return flattenJSON(root).sorted { AppTranslationPathing.dotPath($0.path) < AppTranslationPathing.dotPath($1.path) }
  }

  private static func flattenJSON(
    _ object: [String: Any],
    prefix: [String] = []
  ) -> [(path: [String], value: String)] {
    var entries: [(path: [String], value: String)] = []
    for key in object.keys.sorted() {
      guard let value = object[key] else { continue }
      let path = prefix + [key]
      if let string = value as? String {
        entries.append((path, string))
      } else if let nested = value as? [String: Any] {
        entries.append(contentsOf: flattenJSON(nested, prefix: path))
      }
    }
    return entries
  }

  private static func parseAppleStrings(_ content: String) throws -> [(path: [String], value: String)] {
    let pattern = #"^\s*"((?:\\.|[^"\\])*)"\s*=\s*"((?:\\.|[^"\\])*)"\s*;\s*$"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else {
      throw AppTranslationImportError.invalidFile("Couldn't parse .strings file.")
    }
    let range = NSRange(content.startIndex..., in: content)
    var entries: [(path: [String], value: String)] = []
    regex.enumerateMatches(in: content, options: [], range: range) { match, _, _ in
      guard let match, match.numberOfRanges == 3,
            let keyRange = Range(match.range(at: 1), in: content),
            let valueRange = Range(match.range(at: 2), in: content)
      else { return }
      let key = unescapeAppleStrings(String(content[keyRange]))
      let value = unescapeAppleStrings(String(content[valueRange]))
      let path = key.split(separator: ".").map(String.init)
      guard !path.isEmpty else { return }
      entries.append((path, value))
    }
    if entries.isEmpty {
      throw AppTranslationImportError.invalidFile("No translation entries found in the .strings file.")
    }
    return entries
  }

  private static func parseAndroidXML(_ content: String) throws -> [(path: [String], value: String)] {
    let pattern = #"<string\s+name="([^"]+)"[^>]*>([\s\S]*?)</string>"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else {
      throw AppTranslationImportError.invalidFile("Couldn't parse XML.")
    }
    let range = NSRange(content.startIndex..., in: content)
    var entries: [(path: [String], value: String)] = []
    regex.enumerateMatches(in: content, options: [], range: range) { match, _, _ in
      guard let match, match.numberOfRanges == 3,
            let nameRange = Range(match.range(at: 1), in: content),
            let valueRange = Range(match.range(at: 2), in: content)
      else { return }
      let name = String(content[nameRange])
      let value = unescapeAndroidXML(String(content[valueRange]))
      entries.append(([name], value))
    }
    if entries.isEmpty {
      throw AppTranslationImportError.invalidFile("No <string> entries found in the XML file.")
    }
    return entries
  }

  private static func unescapeAppleStrings(_ value: String) -> String {
    var result = ""
    var iterator = value.makeIterator()
    while let char = iterator.next() {
      if char == "\\", let next = iterator.next() {
        switch next {
        case "n": result.append("\n")
        case "t": result.append("\t")
        case "\"": result.append("\"")
        case "\\": result.append("\\")
        default: result.append(contentsOf: [char, next])
        }
      } else {
        result.append(char)
      }
    }
    return result
  }

  private static func unescapeAndroidXML(_ value: String) -> String {
    var escaped = value
    escaped = escaped.replacingOccurrences(of: "\\'", with: "'")
    escaped = escaped.replacingOccurrences(of: "&quot;", with: "\"")
    escaped = escaped.replacingOccurrences(of: "&lt;", with: "<")
    escaped = escaped.replacingOccurrences(of: "&gt;", with: ">")
    escaped = escaped.replacingOccurrences(of: "&amp;", with: "&")
    return escaped
  }

  private static func effectiveValues(
    values: [TranslationValueDTO],
    appId: UUID,
    keyIds: [UUID]
  ) -> [UUID: String] {
    let keyIdSet = Set(keyIds)
    var valueByKeyId = Dictionary(
      values.filter { $0.appId == nil && keyIdSet.contains($0.keyId) }.map { ($0.keyId, $0.value) },
      uniquingKeysWith: { _, latest in latest }
    )
    for override in values where override.appId == appId && keyIdSet.contains(override.keyId) {
      valueByKeyId[override.keyId] = override.value
    }
    return valueByKeyId
  }

  /// Writes to the same layer export reads: an existing app override is
  /// updated in place; otherwise the shared default is updated.
  private static func storageAppId(
    keyId: UUID,
    lang: String,
    appId: UUID,
    values: [TranslationValueDTO]
  ) -> UUID? {
    let hasOverride = values.contains {
      $0.keyId == keyId && $0.lang == lang && $0.appId == appId
    }
    return hasOverride ? appId : nil
  }
}

// MARK: - Path index

private struct PathIndex {
  private let bySegments: [[String]: TranslationKeyDTO]
  private let byAndroidName: [String: TranslationKeyDTO]

  init(keys: [TranslationKeyDTO], groupsById: [UUID: TranslationGroupDTO]) {
    var bySegments: [[String]: TranslationKeyDTO] = [:]
    var byAndroidName: [String: TranslationKeyDTO] = [:]
    for key in keys {
      let path = AppTranslationPathing.fullPath(for: key, groupsById: groupsById)
      bySegments[path] = key
      byAndroidName[AppTranslationPathing.androidResourceName(from: path)] = key
    }
    self.bySegments = bySegments
    self.byAndroidName = byAndroidName
  }

  func key(forPath path: [String], format: TranslationExportFormat) -> TranslationKeyDTO? {
    switch format {
    case .xml:
      guard let name = path.first else { return nil }
      return byAndroidName[name]
    case .json, .strings:
      return bySegments[path]
    }
  }
}