//
//  WorkspaceVcsUsecase.swift
//  Mimik
//

import Foundation
import os

final class WorkspaceVcsUsecase {
  private static let activeSyncs = OSAllocatedUnfairLock(initialState: Set<UUID>())
  private let workspaceRepository: WorkspaceRepository
  private let exportUsecase: ExportWorkspaceUsecase
  private let snapshotRepository: WorkspaceSnapshotRepository

  init(
    workspaceRepository: WorkspaceRepository,
    exportUsecase: ExportWorkspaceUsecase,
    snapshotRepository: WorkspaceSnapshotRepository
  ) {
    self.workspaceRepository = workspaceRepository
    self.exportUsecase = exportUsecase
    self.snapshotRepository = snapshotRepository
  }

  func loadStatus(for workspace: WorkspaceDTO) async -> GitRepositoryStatus {
    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    return GitCommandRunner.repositoryStatus(rootURL: root)
  }

  func loadRemoteSyncState(
    for workspace: WorkspaceDTO,
    fetchFromServer: Bool = false
  ) async -> GitRemoteSyncState {
    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    guard GitCommandRunner.isInsideWorkTree(at: root) else { return .noRemote }
    if fetchFromServer {
      try? GitCommandRunner.fetch(at: root)
    }
    return GitCommandRunner.remoteSyncState(at: root)
  }

  func initializeRepository(for workspace: WorkspaceDTO) async throws -> GitRepositoryStatus {
    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

    let plan = try await repositoryExportPlan(workspaceId: workspace.id)
    _ = try WorkspaceRepositorySnapshotIO.writeSplitSnapshot(plan: plan, to: root)

    if !GitCommandRunner.isInsideWorkTree(at: root) {
      try GitCommandRunner.initRepository(at: root)
    }
    try GitCommandRunner.stageAll(at: root)

    try await workspaceRepository.setVcsRootPath(id: workspace.id, path: root.path)
    return GitCommandRunner.repositoryStatus(rootURL: root)
  }

  func commit(
    workspace: WorkspaceDTO,
    message: String
  ) async throws -> GitRepositoryStatus {
    let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      throw GitCommandError.failed(command: "commit", stderr: "Commit message is required.")
    }

    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    guard GitCommandRunner.isInsideWorkTree(at: root) else {
      throw GitCommandError.invalidRepository(root)
    }

    let plan = try await repositoryExportPlan(workspaceId: workspace.id)
    try validateCommitWouldChange(plan: plan, workspace: workspace, root: root)
    guard try WorkspaceRepositorySnapshotIO.writeSplitSnapshot(plan: plan, to: root) else {
      throw GitCommandError.nothingToCommit
    }
    try GitCommandRunner.stageAll(at: root)

    let author = try MimikAuthorPreferences.identityForCommits()
    try GitCommandRunner.commit(at: root, message: trimmed, author: author)
    try await persistContentHash(workspaceId: workspace.id, plan: plan)
    return GitCommandRunner.repositoryStatus(rootURL: root)
  }

  func syncFromRemote(for workspace: WorkspaceDTO) async throws -> (GitRepositoryStatus, WorkspaceSyncSummary) {
    guard Self.activeSyncs.withLock({ $0.insert(workspace.id).inserted }) else {
      throw WorkspaceSyncError("This workspace is already syncing.")
    }
    defer { _ = Self.activeSyncs.withLock { $0.remove(workspace.id) } }
    let root = try repositoryRoot(for: workspace)
    let git = try WorkspaceGitSync(root: root)
    let remote = try WorkspaceRepositorySnapshotIO.loadSnapshot(fromRepositoryRoot: root, gitRevision: git.remote)
    let base = git.base == git.remote ? remote : try WorkspaceRepositorySnapshotIO.loadSnapshot(fromRepositoryRoot: root, gitRevision: git.base)
    let local = try await exportUsecase.exportForRepository(workspaceId: workspace.id)
    var result = try WorkspaceSnapshotMerger.merge(base: base, local: local, remote: remote)
    var matchesHead = false
    if git.base == git.remote {
      let head = git.head == git.remote ? remote : try WorkspaceRepositorySnapshotIO.loadSnapshot(fromRepositoryRoot: root, gitRevision: git.head)
      matchesHead = try WorkspaceSnapshotMerger.merge(base: head, local: local, remote: head).summary.kept.isEmpty
    }
    let prepared = try git.prepare(snapshot: result.snapshot, matchesRemote: result.summary.kept.isEmpty,
                                   matchesHead: matchesHead, author: MimikAuthorPreferences.identityForCommits)
    try git.checkCheckout()
    if !result.summary.incoming.isEmpty {
      // Apply Core Data first. If Git cannot advance, the original merge base is still available
      // and retrying the same three-way merge preserves already-applied changes.
      _ = try await snapshotRepository.replaceWorkspaceFromSnapshot(workspaceId: workspace.id, snapshot: result.snapshot, expected: local)
    }
    do { try git.advance(to: prepared) } catch {
      throw WorkspaceSyncError("Could not finish updating Git. Your workspace edits are saved. Sync again after checking the repository. \(error.localizedDescription)")
    }
    result.summary.revision = git.remote
    return (GitCommandRunner.repositoryStatus(rootURL: root), result.summary)
  }

  func listCommits(for workspace: WorkspaceDTO, limit: Int = 50) async -> [GitCommitSummary] {
    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    guard GitCommandRunner.isInsideWorkTree(at: root) else { return [] }
    return GitCommandRunner.log(at: root, limit: limit)
  }

  func setRemoteOrigin(workspace: WorkspaceDTO, url: String) async throws -> GitRepositoryStatus {
    let root = try repositoryRoot(for: workspace)
    try GitCommandRunner.setRemoteOrigin(at: root, url: url)
    return GitCommandRunner.repositoryStatus(rootURL: root)
  }

  func push(workspace: WorkspaceDTO) async throws -> GitRepositoryStatus {
    let root = try repositoryRoot(for: workspace)
    try GitCommandRunner.push(at: root)
    return GitCommandRunner.repositoryStatus(rootURL: root)
  }

  private func repositoryRoot(for workspace: WorkspaceDTO) throws -> URL {
    let root = WorkspaceVcsPaths.resolveRoot(storedPath: workspace.vcsRootPath, workspace: workspace)
    guard GitCommandRunner.isInsideWorkTree(at: root) else {
      throw GitCommandError.invalidRepository(root)
    }
    return root
  }

  private func repositoryExportPlan(workspaceId: UUID) async throws -> RepositorySnapshotPlan {
    let snapshot = try await exportUsecase.exportForRepository(workspaceId: workspaceId)
    return try WorkspaceRepositorySnapshotIO.plan(for: snapshot)
  }

  private func validateCommitWouldChange(
    plan: RepositorySnapshotPlan,
    workspace: WorkspaceDTO,
    root: URL
  ) throws {
    if WorkspaceRepositorySnapshotIO.contentMatchesHead(plan: plan, at: root) {
      throw GitCommandError.nothingToCommit
    }
    if WorkspaceRepositorySnapshotIO.matchesStoredAndWorkingTree(
      plan: plan,
      storedContentHash: workspace.vcsLastCommittedContentHash,
      repoRoot: root
    ) {
      throw GitCommandError.nothingToCommit
    }
  }

  private func persistContentHash(workspaceId: UUID, plan: RepositorySnapshotPlan) async throws {
    _ = try await workspaceRepository.setVcsLastCommittedContentHash(
      id: workspaceId,
      hash: plan.contentHash
    )
  }
}
