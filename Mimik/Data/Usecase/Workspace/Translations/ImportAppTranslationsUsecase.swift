//
//  ImportAppTranslationsUsecase.swift
//  Mimik
//

import Foundation

class ImportAppTranslationsUsecase {
  private let repo: WSTranslationRepo
  private let valueUsecase: TranslationValueUsecase
  private let listAppsUsecase: ListWorkspaceAppsUsecase

  private static let importProvenance = "{\"source\":\"file-import\"}"

  init(
    repo: WSTranslationRepo,
    valueUsecase: TranslationValueUsecase,
    listAppsUsecase: ListWorkspaceAppsUsecase
  ) {
    self.repo = repo
    self.valueUsecase = valueUsecase
    self.listAppsUsecase = listAppsUsecase
  }

  func prepare(
    workspaceId: UUID,
    lang: String,
    format: TranslationExportFormat,
    content: String
  ) async throws -> AppTranslationImportPlan {
    let parsed = try parse(content: content, format: format)
    guard !parsed.isEmpty else { throw AppTranslationImportError.emptyFile }

    async let keysTask = repo.fetchKeysByWorkspaceId(workspaceId: workspaceId)
    async let groupsTask = repo.fetchAllGroups(workspaceId: workspaceId)
    async let appsTask = listAppsUsecase.list(workspaceId: workspaceId)
    let (allKeys, allGroups, apps) = try await (keysTask, groupsTask, appsTask)

    let groupsById = Dictionary(uniqueKeysWithValues: allGroups.map { ($0.id, $0) })
    let index = try PathIndex(keys: allKeys, groupsById: groupsById)

    let values = try await repo.fetchValues(forKeyIds: allKeys.map(\.id))
      .filter { $0.lang == lang }

    var rows: [AppTranslationImportRow] = []
    for entry in parsed {
      let key = index.key(forPath: entry.path, format: format)
      guard let key else {
        rows.append(
          AppTranslationImportRow(
            pathSegments: entry.path,
            keyId: nil,
            importedValue: entry.value
          )
        )
        continue
      }

      let targets = apps.compactMap { app -> AppTranslationImportTarget? in
        guard !key.excludedApps.contains(app.id) else { return nil }
        let local = Self.effectiveValue(
          values: values,
          appId: app.id,
          keyId: key.id
        )
        let status = Self.status(local: local, imported: entry.value)
        return AppTranslationImportTarget(
          appId: app.id,
          appName: app.name,
          localValue: local,
          status: status,
          isSelected: true,
          resolution: .keepLocal
        )
      }

      rows.append(
        AppTranslationImportRow(
          pathSegments: entry.path,
          keyId: key.id,
          importedValue: entry.value,
          appTargets: targets
        )
      )
    }

    rows.sort { $0.displayPath.localizedCaseInsensitiveCompare($1.displayPath) == .orderedAscending }
    let appOptions = apps.map { AppTranslationImportAppOption(id: $0.id, name: $0.name) }
    return AppTranslationImportPlan(
      workspaceId: workspaceId,
      lang: lang,
      format: format,
      apps: appOptions,
      rows: rows
    )
  }

  func apply(_ plan: AppTranslationImportPlan) async throws -> Int {
    var applied = 0
    for row in plan.rows {
      guard let keyId = row.keyId else { continue }
      for target in row.appTargets where plan.shouldApply(target) {
        _ = try await valueUsecase.save(
          keyId: keyId,
          lang: plan.lang,
          value: row.importedValue,
          translatedBy: Self.importProvenance,
          appId: target.appId
        )
        applied += 1
      }
    }
    return applied
  }

  private static func status(local: String, imported: String) -> AppTranslationImportTargetStatus {
    if local.isEmpty { return .newValue }
    if local == imported { return .unchanged }
    return .conflict
  }

  private static func effectiveValue(
    values: [TranslationValueDTO],
    appId: UUID,
    keyId: UUID
  ) -> String {
    if let override = values.first(where: { $0.keyId == keyId && $0.appId == appId }) {
      return override.value
    }
    return values.first(where: { $0.keyId == keyId && $0.appId == nil })?.value ?? ""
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
}

// MARK: - Path index

private struct PathIndex {
  private let bySegments: [[String]: TranslationKeyDTO]
  private let byAndroidName: [String: TranslationKeyDTO]

  init(keys: [TranslationKeyDTO], groupsById: [UUID: TranslationGroupDTO]) throws {
    var bySegments: [[String]: TranslationKeyDTO] = [:]
    var byAndroidName: [String: TranslationKeyDTO] = [:]
    for key in keys {
      let path = AppTranslationPathing.fullPath(for: key, groupsById: groupsById)
      guard bySegments.updateValue(key, forKey: path) == nil else {
        throw AppTranslationImportError.invalidFile("The file maps to duplicate translation path \(AppTranslationPathing.displayPath(path)).")
      }
      let androidName = AppTranslationPathing.androidResourceName(from: path)
      guard byAndroidName.updateValue(key, forKey: androidName) == nil else {
        throw AppTranslationImportError.invalidFile("The workspace contains duplicate Android resource name \(androidName).")
      }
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
