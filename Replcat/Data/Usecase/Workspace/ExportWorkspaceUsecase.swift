//
//  ExportWorkspaceUsecase.swift
//  Replcat
//

import Foundation

final class ExportWorkspaceUsecase {
  private let snapshots: WorkspaceSnapshotRepository

  init(snapshots: WorkspaceSnapshotRepository) {
    self.snapshots = snapshots
  }

  func export(workspaceId: UUID) async throws -> WorkspaceSnapshotFile {
    try await snapshots.export(workspaceId: workspaceId)
  }

  func exportJSON(workspaceId: UUID) async throws -> String {
    let snapshot = try await export(workspaceId: workspaceId)
    return try WorkspaceSnapshotCodec.encodeToString(snapshot)
  }

  /// Repository export: stable `exportedAt` so Git only tracks real content changes.
  func exportForRepository(workspaceId: UUID) async throws -> WorkspaceSnapshotFile {
    let snapshot = try await export(workspaceId: workspaceId)
    return WorkspaceSnapshotFile(
      schemaVersion: snapshot.schemaVersion,
      format: snapshot.format,
      exportedAt: Date(timeIntervalSince1970: 0),
      workspace: snapshot.workspace,
      languages: snapshot.languages,
      apps: snapshot.apps,
      translationGroups: snapshot.translationGroups,
      translationKeys: snapshot.translationKeys,
      translationValues: snapshot.translationValues
    )
  }

  func suggestedFilename(for workspaceName: String) -> String {
    let sanitized =
      workspaceName
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: "/", with: "-")
      .replacingOccurrences(of: ":", with: "-")
    let base = sanitized.isEmpty ? "workspace" : sanitized
    return "\(base).\(ReplcatWorkspaceExportSchema.preferredFilenameExtension)"
  }
}