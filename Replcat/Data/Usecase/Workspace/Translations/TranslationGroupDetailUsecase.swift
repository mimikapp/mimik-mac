//
//  TranslationGroupDetailUsecase.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 04/05/26.
//

import Foundation

class TranslationGroupDetailUsecase {
  private let repo: WSTranslationRepo

  init(repo: WSTranslationRepo) {
    self.repo = repo
  }
  
  func getGroup(
    id: UUID
  ) async throws -> TranslationGroupDTO {
    let res = try await repo.fetchGroup(id: id)
    if res == nil {
      throw FetchError.NotFound
    }
    return res!
  }
  
  func getChildren(id: UUID) async throws -> [TranslationGroupDTO] {
    return try await repo.fetchGroupsByParent(parentId: id)
  }

  func getKeys(groupId: UUID) async throws -> [TranslationKeyDTO] {
    return try await repo.fetchKeysByGroupId(groupId: groupId)
  }
  func getWorkspaceKeys(workspaceId: UUID) async throws -> [TranslationKeyDTO] {
    try await repo.fetchKeysByWorkspaceId(workspaceId: workspaceId)
  }
  func getAllGroups(workspaceId: UUID) async throws -> [TranslationGroupDTO] {
    try await repo.fetchAllGroups(workspaceId: workspaceId)
  }

  func deleteKey(id: UUID) async throws {
    let values = try await repo.fetchValues(forKeyIds: [id])
    for value in values { try await repo.deleteValue(id: value.id) }
    try await repo.deleteKey(id: id)
  }
  
  func getRootGroupsByWorkspaceId(workspaceId: UUID) async throws -> [TranslationGroupDTO] {
    return try await repo.fetchRootGroupsByWorkspaceId(workspaceId: workspaceId)
  }

}
