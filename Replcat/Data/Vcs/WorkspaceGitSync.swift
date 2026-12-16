import Foundation

/// A fixed pair of commits for one sync. The user's checkout is only advanced by fast-forward.
struct WorkspaceGitSync {
  let root: URL
  let branch: String
  let head: String
  let remote: String
  let base: String

  init(root: URL) throws {
    self.root = root
    branch = try GitCommandRunner.run(in: root, arguments: ["symbolic-ref", "--short", "HEAD"])
    guard GitCommandRunner.hasCommits(at: root) else { throw GitCommandError.noCommitsYet }
    head = try GitCommandRunner.run(in: root, arguments: ["rev-parse", "HEAD"])
    try GitCommandRunner.run(in: root, arguments: ["fetch", "origin", "+refs/heads/\(branch):refs/remotes/origin/\(branch)"])
    guard let revision = try? GitCommandRunner.run(in: root, arguments: ["rev-parse", "--verify", "refs/remotes/origin/\(branch)^{commit}"]) else {
      throw GitCommandError.remoteBranchNotFound
    }
    remote = revision
    guard let ancestor = try? GitCommandRunner.run(in: root, arguments: ["merge-base", head, remote]) else {
      throw WorkspaceSyncError("Sync needs a common commit. Check that origin and the current branch belong to this workspace.")
    }
    base = ancestor
    try checkCheckout()
  }

  func checkCheckout() throws {
    guard try GitCommandRunner.run(in: root, arguments: ["rev-parse", "HEAD"]) == head,
          try GitCommandRunner.run(in: root, arguments: ["symbolic-ref", "--short", "HEAD"]) == branch,
          try !GitCommandRunner.hasStagedOrUnstagedChanges(at: root) else {
      throw WorkspaceSyncError("The Git checkout has pending changes or the branch moved. Save your file changes and sync again.")
    }
  }

  /// Build the combined history off-branch. Keep both parents on divergence and let Git merge
  /// files outside the workspace snapshot. Only Replcat's own JSON conflicts can be resolved here.
  func prepare(snapshot: WorkspaceSnapshotFile, matchesRemote: Bool, matchesHead: Bool,
               author: () throws -> GitUserIdentity) throws -> String {
    if base == head && matchesRemote { return remote }
    if base == remote && matchesHead { return head }

    let divergent = base != head && base != remote
    let start = base == remote ? head : remote
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("replcat-sync-\(UUID())")
    let identity = try author()
    try GitCommandRunner.run(in: root, arguments: ["worktree", "add", "--detach", temp.path, start])
    defer { _ = try? GitCommandRunner.run(in: root, arguments: ["worktree", "remove", "--force", temp.path]) }
    if divergent {
      do {
        try GitCommandRunner.run(in: temp, arguments: ["-c", "user.name=\(identity.name)", "-c", "user.email=\(identity.email)",
                                                       "merge", "--no-commit", "--no-ff", head])
      } catch {
        let conflicts = try GitCommandRunner.run(in: temp, arguments: ["diff", "--name-only", "--diff-filter=U"])
        guard !conflicts.isEmpty, conflicts.split(separator: "\n").allSatisfy({ Self.isSnapshotPath(String($0)) }) else {
          throw WorkspaceSyncError("Git could not combine the branches automatically. \(error.localizedDescription)")
        }
      }
    }

    // Rebuild managed files in the temporary checkout, including deleted records and legacy backups.
    let entries = try GitCommandRunner.run(in: temp, arguments: ["ls-files", "--stage", "-z", "--", "replcat", "workspace.replcat.json"])
    guard !entries.split(separator: "\0").contains(where: { $0.hasPrefix("120000 ") || $0.hasPrefix("160000 ") }) else {
      throw WorkspaceSyncError("The workspace snapshot includes a symbolic link or submodule.")
    }
    let files = try GitCommandRunner.run(in: temp, arguments: ["ls-files", "-z"])
    let managed = Set(files.split(separator: "\0").map(String.init).filter(Self.isSnapshotPath))
    for path in managed {
      let url = temp.appendingPathComponent(path)
      if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
    _ = try WorkspaceRepositorySnapshotIO.writeSplitSnapshot(snapshot, to: temp)
    try GitCommandRunner.stageAll(at: temp)
    if try divergent || GitCommandRunner.hasStagedOrUnstagedChanges(at: temp) {
      try GitCommandRunner.commit(at: temp, message: "Sync workspace with remote", author: identity)
    }
    return try GitCommandRunner.run(in: temp, arguments: ["rev-parse", "HEAD"])
  }

  private static func isSnapshotPath(_ path: String) -> Bool {
    let schema = ReplcatWorkspaceExportSchema.self
    if path == schema.legacyRepositorySnapshotFileName { return true }
    let parts = path.split(separator: "/").map(String.init)
    guard parts.first == schema.repositoryDirectoryName else { return false }
    if parts.count == 2 {
      return [schema.repositoryManifestFileName, schema.repositoryWorkspaceFileName,
              schema.repositoryLanguagesFileName, schema.repositoryAppsFileName].contains(parts[1])
    }
    guard parts.count == 3, [schema.repositoryGroupsDirectoryName, schema.repositoryKeysDirectoryName,
                             schema.repositoryValuesDirectoryName].contains(parts[1]) else { return false }
    return parts[2].hasSuffix(".json") && UUID(uuidString: String(parts[2].dropLast(5))) != nil
  }

  func advance(to prepared: String) throws {
    try checkCheckout()
    if prepared != head {
      try GitCommandRunner.run(in: root, arguments: ["merge", "--ff-only", "--no-overwrite-ignore", prepared])
    }
  }
}
