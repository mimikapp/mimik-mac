//
//  WorkspaceSnapshotRepository.swift
//  Replcat
//

import Foundation

protocol WorkspaceSnapshotRepository {
  func export(workspaceId: UUID) async throws -> WorkspaceSnapshotFile

  func importSnapshot(
    _ snapshot: WorkspaceSnapshotFile,
    resolvedName: String
  ) async throws -> WorkspaceDTO

  func replaceWorkspaceFromSnapshot(
    workspaceId: UUID,
    snapshot: WorkspaceSnapshotFile,
    expected: WorkspaceSnapshotFile
  ) async throws -> WorkspaceDTO
}

final class WorkspaceSnapshotRepositoryImpl: WorkspaceSnapshotRepository {
  private let localSource: WorkspaceSnapshotLocalDataSource

  init(localSource: WorkspaceSnapshotLocalDataSource) {
    self.localSource = localSource
  }

  func export(workspaceId: UUID) async throws -> WorkspaceSnapshotFile {
    try await localSource.export(workspaceId: workspaceId)
  }

  func importSnapshot(
    _ snapshot: WorkspaceSnapshotFile,
    resolvedName: String
  ) async throws -> WorkspaceDTO {
    try await localSource.importSnapshot(snapshot, resolvedName: resolvedName)
  }

  func replaceWorkspaceFromSnapshot(
    workspaceId: UUID,
    snapshot: WorkspaceSnapshotFile,
    expected: WorkspaceSnapshotFile
  ) async throws -> WorkspaceDTO {
    try await localSource.replaceWorkspaceFromSnapshot(workspaceId: workspaceId, snapshot, expected: expected)
  }
}