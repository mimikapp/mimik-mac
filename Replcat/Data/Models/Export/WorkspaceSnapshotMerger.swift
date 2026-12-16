import Foundation

struct SyncChange: Codable, Equatable {
  enum Action: String, Codable { case added, updated, deleted }
  let kind: String
  let action: Action
  let title: String
  let before: String?
  let after: String?
}

struct WorkspaceSyncSummary: Codable {
  var incoming: [SyncChange] = []
  var kept: [SyncChange] = []
  var revision = ""
  var date = Date()

  var headline: String {
    switch incoming.count {
    case 0: "Already up to date"
    case 1: "1 change from Git"
    default: "\(incoming.count) changes from Git"
    }
  }

  private static func url(for workspace: UUID) throws -> URL {
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                             appropriateFor: nil, create: true)
    return support.appendingPathComponent("Replcat/Sync Summaries/\(workspace.uuidString).json")
  }

  func save(for workspace: UUID) throws {
    let url = try Self.url(for: workspace)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(self).write(to: url, options: .atomic)
  }

  static func latest(for workspace: UUID) -> Self? {
    guard let data = try? Data(contentsOf: url(for: workspace)) else { return nil }
    return try? JSONDecoder().decode(Self.self, from: data)
  }
}

struct WorkspaceSyncError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

// Index display names once per snapshot so deleted and renamed records can use their original paths.
private struct SnapshotNames {
  let groups: [UUID: WorkspaceTranslationGroupExportRecord]
  let keys: [UUID: WorkspaceTranslationKeyExportRecord]
  let apps: [UUID: String]

  init(_ snapshot: WorkspaceSnapshotFile) {
    groups = Dictionary(uniqueKeysWithValues: snapshot.translationGroups.map { ($0.id, $0) })
    keys = Dictionary(uniqueKeysWithValues: snapshot.translationKeys.map { ($0.id, $0) })
    apps = Dictionary(uniqueKeysWithValues: snapshot.apps.map { ($0.id, $0.name) })
  }

  func path(group: UUID?, leaf: String) -> String {
    var parts = [leaf]
    var current = group
    while let id = current, let record = groups[id], record.parentGroupId != nil {
      parts.append(record.key)
      current = record.parentGroupId
    }
    return parts.reversed().joined(separator: " › ")
  }
}

enum WorkspaceSnapshotMerger {
  struct Result {
    let snapshot: WorkspaceSnapshotFile
    var summary: WorkspaceSyncSummary
  }

  static func merge(base: WorkspaceSnapshotFile, local: WorkspaceSnapshotFile,
                    remote: WorkspaceSnapshotFile) throws -> Result {
    guard base.workspace.id == local.workspace.id, local.workspace.id == remote.workspace.id else {
      throw GitCommandError.snapshotWorkspaceMismatch
    }
    for snapshot in [base, local, remote] { try snapshot.validateForImport() }
    let names = [base, local, remote].map(SnapshotNames.init)
    var summary = WorkspaceSyncSummary()

    // Compare user-visible fields. Timestamps and access metadata vary between Core Data and Git.
    func mergeRows<T, Content: Equatable>(
      _ kind: String, _ original: [T], _ ours: [T], _ theirs: [T],
      id: (T) -> String, content: (T) -> Content, title: (T, SnapshotNames) -> String,
      detail: (T, SnapshotNames) -> String
    ) throws -> [T] {
      func indexed(_ rows: [T]) throws -> [String: T] {
        var index: [String: T] = [:]
        for row in rows {
          guard index.updateValue(row, forKey: id(row)) == nil else {
            throw WorkspaceSyncError("Duplicate \(kind.lowercased()) in workspace snapshot.")
          }
        }
        return index
      }
      let b = try indexed(original), l = try indexed(ours), r = try indexed(theirs)
      var rows: [T] = []
      for key in Set(b.keys).union(l.keys).union(r.keys).sorted() {
        let old = b[key], left = l[key], right = r[key]
        let ancestor = old.map(content), localValue = left.map(content), remoteValue = right.map(content)
        if localValue == remoteValue {
          if let right { rows.append(right) }
          continue
        }
        let incoming = localValue == ancestor
        guard incoming || remoteValue == ancestor else {
          let label = left.map { title($0, names[1]) } ?? right.map { title($0, names[2]) } ?? key
          throw WorkspaceSyncError("Sync conflict in \(kind.lowercased()) “\(label)”. Both copies changed since their common commit.")
        }
        let chosen = incoming ? right : left
        let chosenNames = names[incoming ? 2 : 1]
        let label = chosen.map { title($0, chosenNames) } ?? old.map { title($0, names[0]) } ?? key
        let change = SyncChange(kind: kind, action: old == nil ? .added : chosen == nil ? .deleted : .updated,
                                title: label, before: old.map { detail($0, names[0]) },
                                after: chosen.map { detail($0, chosenNames) })
        if incoming { summary.incoming.append(change) } else { summary.kept.append(change) }
        if let chosen { rows.append(chosen) }
      }
      return rows
    }

    let workspaces = try mergeRows("Workspace", [base.workspace], [local.workspace], [remote.workspace],
      id: { $0.id.uuidString }, content: { [$0.name, $0.description, $0.defaultLanguageCode] },
      title: { w, _ in w.name }, detail: { w, _ in [w.name, w.description, w.defaultLanguageCode].joined(separator: " · ") })
    let languages = try mergeRows("Language", base.languages, local.languages, remote.languages,
      id: { $0.id.uuidString }, content: { [$0.code, String($0.active), $0.author] },
      title: { l, _ in l.code }, detail: { l, _ in "\(l.code) · \(l.active ? "Active" : "Inactive")" })
    let apps = try mergeRows("App", base.apps, local.apps, remote.apps,
      id: { $0.id.uuidString }, content: { [$0.name, $0.description, $0.platformId] },
      title: { a, _ in a.name }, detail: { a, _ in [a.name, a.platformId, a.description].joined(separator: " · ") })
    let groups = try mergeRows("Group", base.translationGroups, local.translationGroups, remote.translationGroups,
      id: { $0.id.uuidString }, content: { [$0.key, $0.parentGroupId?.uuidString ?? ""] },
      title: { g, n in n.path(group: g.parentGroupId, leaf: g.key) },
      detail: { g, n in n.path(group: g.parentGroupId, leaf: g.key) })
    let keys = try mergeRows("Key", base.translationKeys, local.translationKeys, remote.translationKeys,
      id: { $0.id.uuidString }, content: { [$0.key, $0.groupId?.uuidString ?? "", $0.author] + $0.excludedAppIds.map(\.uuidString).sorted() },
      title: { k, n in n.path(group: k.groupId, leaf: k.key) },
      detail: { k, n in
        let path = n.path(group: k.groupId, leaf: k.key)
        let excluded = k.excludedAppIds.compactMap { n.apps[$0] }.sorted()
        return excluded.isEmpty ? path : "\(path) · Excluded: \(excluded.joined(separator: ", "))"
      })
    let values = try mergeRows("Translation", base.translationValues, local.translationValues, remote.translationValues,
      id: { "\($0.keyId)|\($0.appId?.uuidString ?? "")|\($0.languageCode)" },
      content: { [$0.value, String($0.approved), $0.approvedBy, $0.translatedBy] },
      title: { v, n in
        let path = n.keys[v.keyId].map { n.path(group: $0.groupId, leaf: $0.key) } ?? v.keyId.uuidString
        let scope = v.appId.flatMap { n.apps[$0] }.map { "\($0) override" } ?? "Shared"
        return "\(path) · \(v.languageCode) · \(scope)"
      }, detail: { v, _ in
        var lines = [v.value]
        if v.approved { lines.append("Approved") }
        if !v.approvedBy.isEmpty { lines.append("Reviewer: \(v.approvedBy)") }
        if !v.translatedBy.isEmpty { lines.append("Translator: \(v.translatedBy)") }
        return lines.joined(separator: "\n")
      })

    let snapshot = WorkspaceSnapshotFile(schemaVersion: max(local.schemaVersion, remote.schemaVersion),
      format: local.format, exportedAt: Date(timeIntervalSince1970: 0), workspace: workspaces[0],
      languages: languages, apps: apps, translationGroups: groups, translationKeys: keys, translationValues: values)
    do { try snapshot.validateForImport() } catch {
      throw WorkspaceSyncError("Sync conflict between related workspace items. \(error.localizedDescription)")
    }
    return Result(snapshot: snapshot, summary: summary)
  }
}
