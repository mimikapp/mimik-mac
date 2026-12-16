//
//  WSVersionControlViewModel.swift
//  Replcat
//

import Foundation

@Observable
final class WSVersionControlViewModel {
  private let vcsUsecase: WorkspaceVcsUsecase
  private let getWorkspaceUsecase: GetWorkspaceUsecase

  init(
    vcsUsecase: WorkspaceVcsUsecase,
    getWorkspaceUsecase: GetWorkspaceUsecase
  ) {
    self.vcsUsecase = vcsUsecase
    self.getWorkspaceUsecase = getWorkspaceUsecase
  }

  var workspace: WorkspaceDTO?
  var status: GitRepositoryStatus?
  var latestSummary: WorkspaceSyncSummary?
  var showingSummary = false
  var commits: [GitCommitSummary] = []
  var commitMessage: String = ""
  var remoteURL: String = ""
  var authorName: String = ReplcatAuthorPreferences.name
  var authorEmail: String = ReplcatAuthorPreferences.email
  var isLoading = false
  var isSubmitting = false
  var errorMessage: String?
  var successMessage: String?

  private var messageDismissTask: Task<Void, Never>?

  private func presentSuccess(_ message: String) {
    messageDismissTask?.cancel()
    errorMessage = nil
    successMessage = message
    messageDismissTask = scheduleMessageDismiss()
  }

  private func presentError(_ message: String) {
    messageDismissTask?.cancel()
    successMessage = nil
    errorMessage = message
    messageDismissTask = scheduleMessageDismiss()
  }

  private func scheduleMessageDismiss() -> Task<Void, Never> {
    Task {
      try? await Task.sleep(nanoseconds: 25_000_000_000)
      guard !Task.isCancelled else { return }
      await MainActor.run {
        successMessage = nil
        errorMessage = nil
      }
    }
  }

  func loadAuthorFromPreferences() {
    authorName = ReplcatAuthorPreferences.name
    authorEmail = ReplcatAuthorPreferences.email
  }

  func saveAuthor() {
    let wasConfigured = ReplcatAuthorPreferences.isConfigured
    ReplcatAuthorPreferences.name = authorName.trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatAuthorPreferences.email = authorEmail.trimmingCharacters(in: .whitespacesAndNewlines)
    presentSuccess(
      wasConfigured
        ? "Author updated."
        : "Author saved. You can commit workspace snapshots now."
    )
    if let workspace {
      Task {
        let updated = await vcsUsecase.loadStatus(for: workspace)
        await MainActor.run { status = updated }
      }
    }
  }

  var isAuthorValid: Bool {
    let name = authorName.trimmingCharacters(in: .whitespacesAndNewlines)
    let email = authorEmail.trimmingCharacters(in: .whitespacesAndNewlines)
    return !name.isEmpty && !email.isEmpty
  }

  func refresh(workspaceId: UUID) {
    isLoading = true
    errorMessage = nil
    loadAuthorFromPreferences()
    latestSummary = WorkspaceSyncSummary.latest(for: workspaceId)
    Task {
      do {
        let ws = try await getWorkspaceUsecase.get(id: workspaceId)
        let repoStatus = await vcsUsecase.loadStatus(for: ws)
        let history =
          repoStatus.isGitRepository
          ? await vcsUsecase.listCommits(for: ws)
          : []
        await MainActor.run {
          workspace = ws
          status = repoStatus
          commits = history
          remoteURL = repoStatus.remoteOriginURL ?? remoteURL
          errorMessage = nil
          isLoading = false
        }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isLoading = false
        }
      }
    }
  }

  func initializeRepository(workspaceId: UUID) {
    guard let workspace else { return }
    isSubmitting = true
    errorMessage = nil
    successMessage = nil
    Task {
      do {
        let repoStatus = try await vcsUsecase.initializeRepository(for: workspace)
        let ws = try await getWorkspaceUsecase.get(id: workspaceId)
        await MainActor.run {
          self.workspace = ws
          status = repoStatus
          commits = []
          isSubmitting = false
          presentSuccess("Git repository created. Set your author details next.")
        }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isSubmitting = false
        }
      }
    }
  }

  func saveAndCommit(workspaceId: UUID) {
    guard let workspace else { return }
    saveAuthorSilently()
    isSubmitting = true
    errorMessage = nil
    successMessage = nil
    Task {
      do {
        let repoStatus = try await vcsUsecase.commit(
          workspace: workspace,
          message: commitMessage
        )
        await finishWorkspaceAction(
          workspaceId: workspaceId,
          repoStatus: repoStatus,
          success: "Committed workspace snapshot."
        )
        await MainActor.run {
          commitMessage = ""
          isSubmitting = false
        }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isSubmitting = false
        }
      }
    }
  }

  func saveRemote(workspaceId: UUID, onComplete: ((Bool) -> Void)? = nil) {
    guard let workspace else { return }
    isSubmitting = true
    errorMessage = nil
    successMessage = nil
    Task {
      do {
        let repoStatus = try await vcsUsecase.setRemoteOrigin(
          workspace: workspace,
          url: remoteURL
        )
        await MainActor.run {
          status = repoStatus
          remoteURL = repoStatus.remoteOriginURL ?? remoteURL
          isSubmitting = false
          presentSuccess("Remote saved.")
          onComplete?(true)
        }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isSubmitting = false
          onComplete?(false)
        }
      }
    }
  }

  func syncFromRemote(workspaceId: UUID) {
    guard let workspace else { return }
    isSubmitting = true
    errorMessage = nil
    successMessage = nil
    Task {
      do {
        let (repoStatus, summary) = try await vcsUsecase.syncFromRemote(for: workspace)
        var message = summary.headline
        do { try summary.save(for: workspaceId) } catch {
          message += ". The summary could not be saved on this Mac."
        }
        await finishWorkspaceAction(
          workspaceId: workspaceId,
          repoStatus: repoStatus,
          success: message
        )
        await MainActor.run {
          latestSummary = summary
          showingSummary = !summary.incoming.isEmpty
          isSubmitting = false
        }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isSubmitting = false
        }
      }
    }
  }

  func push(workspaceId: UUID) {
    guard let workspace else { return }
    isSubmitting = true
    errorMessage = nil
    successMessage = nil
    Task {
      do {
        let repoStatus = try await vcsUsecase.push(workspace: workspace)
        await finishWorkspaceAction(
          workspaceId: workspaceId,
          repoStatus: repoStatus,
          success: "Pushed to remote."
        )
        await MainActor.run { isSubmitting = false }
      } catch {
        await MainActor.run {
          presentError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
          isSubmitting = false
        }
      }
    }
  }

  var hasRemoteConfigured: Bool {
    let trimmed = remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)
    return !trimmed.isEmpty || status?.remoteOriginURL != nil
  }

  private func saveAuthorSilently() {
    ReplcatAuthorPreferences.name = authorName.trimmingCharacters(in: .whitespacesAndNewlines)
    ReplcatAuthorPreferences.email = authorEmail.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func finishWorkspaceAction(
    workspaceId: UUID,
    repoStatus: GitRepositoryStatus,
    success: String
  ) async {
    guard let workspace else { return }
    let history = await vcsUsecase.listCommits(for: workspace)
    let ws = try? await getWorkspaceUsecase.get(id: workspaceId)
    await MainActor.run {
      if let ws { self.workspace = ws }
      status = repoStatus
      commits = history
      presentSuccess(success)
    }
  }
}
