//
//  UpdateWorkspaceUsecase.swift
//  Replcat
//

import Foundation

class UpdateWorkspaceUsecase {
  private let repo: WorkspaceRepository

  init(repo: WorkspaceRepository) {
    self.repo = repo
  }

  func validate(name: String) -> (Bool, String?) {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
      return (false, "Name is required")
    }
    return (true, nil)
  }

  /// Returns updated workspace, field errors, and an optional general error message.
  func execute(
    id: UUID,
    name: String,
    description: String
  ) async -> (WorkspaceDTO?, String, String) {
    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let (formValid, nameError) = validate(name: trimmedName)
    if !formValid {
      return (nil, nameError ?? "", "Please fix the highlighted fields")
    }

    do {
      let others = try await repo.findByName(name: trimmedName)
      let taken = others.contains { entity in
        guard let entityId = entity.id else { return false }
        return entityId != id
      }
      if taken {
        return (nil, "Name is already used", "")
      }
    } catch {
      return (nil, "", "Couldn't verify workspace name")
    }

    do {
      let updated = try await repo.update(
        id: id,
        name: trimmedName,
        description: description.trimmingCharacters(in: .whitespacesAndNewlines)
      )
      guard let updated else {
        return (nil, "", "Workspace not found")
      }
      return (updated, "", "")
    } catch {
      return (nil, "", "Something went wrong")
    }
  }
}