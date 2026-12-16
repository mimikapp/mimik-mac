//
//  WorkspaceSettingsScreen.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 14/10/25.
//

import SwiftUI
import FactoryKit

struct WSSettingsScreen: View {
  var data: WorkspaceDTO
  var onWorkspaceUpdated: (WorkspaceDTO) -> Void = { _ in }

  @EnvironmentObject var router: AppNavigationRouter
  @State private var viewModel: WSSettingsViewModel
  @State private var name: String = ""
  @State private var description: String = ""
  @State private var nameError: String?
  @State private var profileError: String?
  @State private var showProfileSaved = false

  init(data: WorkspaceDTO, onWorkspaceUpdated: @escaping (WorkspaceDTO) -> Void = { _ in }) {
    self.data = data
    self.onWorkspaceUpdated = onWorkspaceUpdated
    self._viewModel = State(
      wrappedValue: WSSettingsViewModel(
        workspaceRepository: Container.shared.workspaceRepository.resolve(),
        exportUsecase: Container.shared.exportWorkspaceUsecase.resolve(),
        updateWorkspaceUsecase: Container.shared.updateWorkspaceUsecase.resolve()
      )
    )
  }

  var body: some View {
    VStack {
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.white)
    .navigationTitle("Settings - \(data.name)")
    .onAppear {
      syncFieldsFromWorkspace()
    }
    .onChange(of: data.id) { _, _ in
      syncFieldsFromWorkspace()
    }
    .onChange(of: data.updatedAt) { _, _ in
      syncFieldsFromWorkspace()
    }
    .onChange(of: viewModel.events) { _, event in
      guard let eventData = event.data else { return }
      switch eventData {
      case .nameChanged(let updated):
        onWorkspaceUpdated(updated)
      case .deleted, .deleteFailed:
        break
      }
    }
  }

  @State private var showExportSuccess = false

  var content: some View {
    ZStack {
      VStack(alignment: .leading, spacing: 32) {
        generalView()
        backupView()
        deleteView()
        Spacer()
      }

      if viewModel.deleteState.hasError {
        Snackbar(text: viewModel.deleteState.error!, show: true)
      }
      Snackbar(text: "Workspace exported", show: showExportSuccess)
      Snackbar(text: "Workspace saved", show: showProfileSaved)
    }
    .padding(16)
  }

  private func syncFieldsFromWorkspace() {
    name = data.name
    description = data.desc
    nameError = nil
    profileError = nil
  }

  func generalView() -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("General")
        .font(.title)

      AppTextField(
        label: "Name",
        value: $name,
        error: Binding(
          get: { nameError },
          set: { nameError = $0 }
        )
      )

      AppTextEditor(
        label: "Description",
        value: $description,
        error: .constant(nil),
        height: 100
      )

      if let profileError {
        Text(profileError)
          .font(.caption)
          .foregroundColor(AppColors.danger)
      }

      FilledButton(
        text: "Save changes",
        loading: viewModel.profileSaveState.loading,
        onTap: saveProfile
      )
    }
  }

  private func saveProfile() {
    profileError = nil
    nameError = nil
    Task {
      let result = await viewModel.saveProfile(
        id: data.id,
        name: name,
        description: description
      )
      if let field = result.nameError {
        nameError = field
      }
      if let general = result.generalError {
        profileError = general
      }
      if result.workspace != nil {
        showProfileSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
          showProfileSaved = false
        }
      }
    }
  }

  func backupView() -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Backup")
        .font(.title)
      Text(
        "Export a JSON snapshot of this workspace (schema version \(ReplcatWorkspaceExportSchema.currentVersion)) to back up or move it to another Mac."
      )
      .font(.body)
      .foregroundStyle(.secondary)

      if let error = viewModel.exportState.error, viewModel.exportState.hasError {
        Text(error)
          .font(.caption)
          .foregroundColor(AppColors.danger)
      }

      FilledButton(
        text: "Export workspace…",
        loading: viewModel.exportState.loading,
        onTap: exportWorkspace
      )
    }
  }

  private func exportWorkspace() {
    Task {
      do {
        let payload = try await viewModel.exportJSON(
          workspaceId: data.id,
          workspaceName: data.name
        )
        WorkspaceBackupFilePanels.saveExport(
          json: payload.json,
          suggestedFilename: payload.filename
        ) { result in
          switch result {
          case .success:
            showExportSuccess = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
              showExportSuccess = false
            }
          case .failure:
            viewModel.exportState = .failure(error: "Couldn't save the file.")
          }
        }
      } catch {
        // exportState updated in view model
      }
    }
  }

  func deleteView() -> some View {
    return VStack(alignment: .leading) {
      Text("Delete")
        .font(.title)
        .padding(.bottom, 8)

      HStack {
        VStack(alignment: .leading) {
          Text("Delete Workspace")
            .font(.title2)
          Text(
            "Once you delete a workspace, there is no going back. Please be certain."
          )
          .font(.body)
        }

        Spacer(minLength: 16)

        FilledButton(
          text: "Delete",
          loading: viewModel.deleteState.loading,
          bgColor: Color.red,
          onTap: onDeleteWorkspace
        )
      }
      .onChange(of: viewModel.events) { _, event in
        guard let eventData = event.data else { return }
        if case .deleted = eventData {
          router.pop()
        }
        if case .deleteFailed(let message) = eventData {
          print("Deletion failed: \(message)")
        }
      }
    }
  }

  private func onDeleteWorkspace() {
    viewModel.deleteWorkspace(id: data.id)
  }
}

#Preview {
  let workspace = WorkspaceDTO(
    id: UUID(),
    name: "Workspace 1",
    desc: "Workspace 1 Description",
    defLang: "en",
    createdAt: Date(),
    updatedAt: Date(),
    lastAccessed: Date(),
    vcsRootPath: nil,
    vcsLastCommittedContentHash: nil
  )

  VStack {
    WSSettingsScreen(data: workspace)
  }
}