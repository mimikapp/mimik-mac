//
//  WorkspaceSnapshotValidation.swift
//  Replcat
//

import Foundation

extension WorkspaceSnapshotFile {
  func validateForImport() throws {
    guard schemaVersion >= ReplcatWorkspaceExportSchema.minimumImportableVersion,
          schemaVersion <= ReplcatWorkspaceExportSchema.currentVersion
    else {
      throw WorkspaceSnapshotError.unsupportedSchema(version: schemaVersion)
    }

    guard format == ReplcatWorkspaceExportSchema.formatIdentifier else {
      throw WorkspaceSnapshotError.unknownFormat(format)
    }

    let languageCodes = languages.map(\.code)
    let uniqueLangCodes = Set(languageCodes)
    guard uniqueLangCodes.count == languageCodes.count else {
      throw WorkspaceSnapshotError.duplicateLanguageCodes
    }

    if !workspace.defaultLanguageCode.isEmpty,
       !uniqueLangCodes.contains(workspace.defaultLanguageCode)
    {
      throw WorkspaceSnapshotError.invalidDefaultLanguage
    }

    guard Set(apps.map(\.id)).count == apps.count,
          Set(languages.map(\.id)).count == languages.count,
          Set(translationGroups.map(\.id)).count == translationGroups.count,
          Set(translationKeys.map(\.id)).count == translationKeys.count,
          Set(translationValues.map(\.id)).count == translationValues.count else {
      throw WorkspaceSnapshotError.importFailed("The snapshot contains repeated record IDs.")
    }
    let parents = Dictionary(uniqueKeysWithValues: translationGroups.compactMap { group in
      group.parentGroupId.map { (group.id, $0) }
    })
    var checked = Set<UUID>()
    for group in translationGroups {
      var path = Set<UUID>()
      var current: UUID? = group.id
      while let id = current, !checked.contains(id) {
        guard path.insert(id).inserted else {
          throw WorkspaceSnapshotError.importFailed("The snapshot contains a circular group hierarchy.")
        }
        current = parents[id]
      }
      checked.formUnion(path)
    }

    let groupIds = Set(translationGroups.map(\.id))
    for group in translationGroups {
      if let parentId = group.parentGroupId, !groupIds.contains(parentId) {
        throw WorkspaceSnapshotError.brokenGroupParentReference(parentId)
      }
    }

    let appIds = Set(apps.map(\.id))
    for key in translationKeys {
      if let groupId = key.groupId, !groupIds.contains(groupId) {
        throw WorkspaceSnapshotError.brokenKeyGroupReference(groupId)
      }
      for appId in key.excludedAppIds where !appIds.contains(appId) {
        throw WorkspaceSnapshotError.brokenKeyExcludedAppReference(appId)
      }
    }

    let keyIds = Set(translationKeys.map(\.id))
    for value in translationValues {
      if !keyIds.contains(value.keyId) {
        throw WorkspaceSnapshotError.brokenValueKeyReference(value.keyId)
      }
      if let appId = value.appId, !appIds.contains(appId) {
        throw WorkspaceSnapshotError.brokenValueAppReference(appId)
      }
    }
  }
}