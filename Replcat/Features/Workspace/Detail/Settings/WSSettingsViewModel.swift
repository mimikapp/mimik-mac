//
//  WorkspaceSettingsViewModel.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 14/10/25.
//

import Foundation
import CoreData

@Observable
class WSSettingsViewModel {
  private let workspaceRepository: WorkspaceRepository
  private let exportUsecase: ExportWorkspaceUsecase
  private let updateWorkspaceUsecase: UpdateWorkspaceUsecase

  init(
    workspaceRepository: WorkspaceRepository,
    exportUsecase: ExportWorkspaceUsecase,
    updateWorkspaceUsecase: UpdateWorkspaceUsecase
  ) {
    self.workspaceRepository = workspaceRepository
    self.exportUsecase = exportUsecase
    self.updateWorkspaceUsecase = updateWorkspaceUsecase
  }

  var deleteState: ViewState<Void> = ViewState.idle()
  var exportState: ViewState<Void> = ViewState.idle()
  var profileSaveState: ViewState<Void> = ViewState.idle()
  var events: ViewEvent<WSSettingsEvents> = .init(
    isError: false,
    data: nil
  )

  func saveProfile(
    id: UUID,
    name: String,
    description: String
  ) async -> (workspace: WorkspaceDTO?, nameError: String?, generalError: String?) {
    await MainActor.run { profileSaveState = .loading() }
    let (updated, nameError, generalError) = await updateWorkspaceUsecase.execute(
      id: id,
      name: name,
      description: description
    )
    if let updated {
      await MainActor.run {
        profileSaveState = .success(data: ())
        events = .push(WSSettingsEvents.nameChanged(updated))
      }
      return (updated, nil, nil)
    }
    let message = generalError.isEmpty ? nil : generalError
    let fieldError = nameError.isEmpty ? nil : nameError
    await MainActor.run {
      profileSaveState = .failure(error: message ?? fieldError ?? "Couldn't save")
    }
    try? await Task.sleep(nanoseconds: 3_000_000_000)
    await MainActor.run { profileSaveState = .idle() }
    return (nil, fieldError, message)
  }

  func deleteWorkspace(id: UUID) {
    deleteState = .loading()

    Task {
      do {
        try await workspaceRepository.delete(id: id)
        await MainActor.run {
          deleteState = .success(data: ())
          events = .push(WSSettingsEvents.deleted)
        }
      } catch {
        await MainActor.run {
          deleteState = .failure(error: "Unable to delete workspace")
        }

        try? await Task.sleep(nanoseconds: 4_000_000_000)
        await MainActor.run {
          deleteState = .idle()
        }
      }
    }
  }

  func exportJSON(workspaceId: UUID, workspaceName: String) async throws -> (json: String, filename: String) {
    await MainActor.run { exportState = .loading() }
    do {
      let json = try await exportUsecase.exportJSON(workspaceId: workspaceId)
      let filename = exportUsecase.suggestedFilename(for: workspaceName)
      await MainActor.run { exportState = .success(data: ()) }
      return (json, filename)
    } catch {
      let message = (error as? LocalizedError)?.errorDescription
        ?? "Couldn't export this workspace."
      await MainActor.run { exportState = .failure(error: message) }
      throw error
    }
  }
}