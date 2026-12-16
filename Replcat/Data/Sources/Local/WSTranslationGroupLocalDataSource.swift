//
//  WSTranslationGroupLocalDataSource.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 28/11/25.
//

@preconcurrency import CoreData

class WSTranslationGroupLocalDataSource {
  private let context: NSManagedObjectContext
  
  init(context: NSManagedObjectContext) {
    self.context = context
  }
  
  private func _fetchOneByIdRequest(id: UUID) -> NSFetchRequest<TranslationGroupEntity> {
    let request: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    request.fetchLimit = 1
    
    return request
  }
  
  func fetchRootGroupsByWorkspaceId(workspaceId: UUID) async throws -> [TranslationGroupEntity] {
    let request: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
    request.predicate = NSPredicate(format: "workspaceId == %@ and parentGroupId == nil", workspaceId as CVarArg)
    request.sortDescriptors = [
      NSSortDescriptor(key: "createdAt", ascending: true)
    ]
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func fetchByParentId(id: UUID) async throws -> [TranslationGroupEntity] {
    let request: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
    request.predicate = NSPredicate(format: "parentGroupId == %@", id as CVarArg)
    request.sortDescriptors = [
      NSSortDescriptor(key: "createdAt", ascending: true)
    ]
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func fetchById(id: UUID) async throws -> TranslationGroupEntity? {
    return try await context.perform { [context] in try context.fetch(self._fetchOneByIdRequest(id: id)).first }
  }
  
  func fetchByWorkspaceId(workspaceId: UUID) async throws -> [TranslationGroupEntity] {
    let request: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
    request.predicate = NSPredicate(format: "workspaceId == %@", workspaceId as CVarArg)
    request.sortDescriptors = [
        NSSortDescriptor(key: "createdAt", ascending: true)
    ]
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func findByKey(
    key: String,
    workspaceId: UUID,
    parentGroupId: UUID? = nil
  ) async throws -> [TranslationGroupEntity] {
    let request: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
    if let parentGroupId {
      request.predicate = NSPredicate(format: "key == %@ and workspaceId == %@ and parentGroupId == %@", key as CVarArg, workspaceId as CVarArg, parentGroupId as CVarArg)
    } else {
      request.predicate = NSPredicate(format: "key == %@ and workspaceId == %@", key as CVarArg, workspaceId as CVarArg)
    }
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func create(
    key: String,
    workspaceId: UUID,
    parentGroupId: UUID? = nil
  ) async throws -> TranslationGroupDTO {
    return try await context.perform { [context] in
      let doc = TranslationGroupEntity(context: context)
      doc.id = UUID(); doc.key = key; doc.workspaceId = workspaceId; doc.parentGroupId = parentGroupId
      doc.createdAt = Date(); doc.updatedAt = Date()
      try context.save()
      return doc.toDTO()
    }
  }

  func delete(id: UUID) async throws {
    let request = _fetchOneByIdRequest(id: id)

    try await context.perform {
      [weak context] in

      if let object = try context?.fetch(request).first {
        context?.delete(object)
        try context?.save()
      }
    }
  }

  func deleteSubtree(groupIds: [UUID]) async throws {
    guard !groupIds.isEmpty else { return }
    try await context.perform { [context] in
      let keyRequest: NSFetchRequest<TranslationKeyEntity> = TranslationKeyEntity.fetchRequest()
      keyRequest.predicate = NSPredicate(format: "groupId IN %@", groupIds as CVarArg)
      let keys = try context.fetch(keyRequest)
      let keyIds = keys.compactMap(\.id)

      if !keyIds.isEmpty {
        let valueRequest: NSFetchRequest<TranslationValueEntity> = TranslationValueEntity.fetchRequest()
        valueRequest.predicate = NSPredicate(format: "keyId IN %@", keyIds as CVarArg)
        try context.fetch(valueRequest).forEach(context.delete)
      }
      keys.forEach(context.delete)

      let groupRequest: NSFetchRequest<TranslationGroupEntity> = TranslationGroupEntity.fetchRequest()
      groupRequest.predicate = NSPredicate(format: "id IN %@", groupIds as CVarArg)
      try context.fetch(groupRequest).forEach(context.delete)
      try context.save()
    }
  }

  func rename(id: UUID, name: String) async throws -> TranslationGroupDTO {
    return try await context.perform { [context] in
      guard let doc = try context.fetch(self._fetchOneByIdRequest(id: id)).first else { throw FetchError.NotFound }
      doc.key = name
      doc.updatedAt = Date()
      try context.save()
      return doc.toDTO()
    }
  }
}
