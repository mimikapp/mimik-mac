//
//  WSAppsLocalDataSource.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 24/11/25.
//

@preconcurrency import CoreData

final class WSAppsLocalDataSource {
  private let context: NSManagedObjectContext
  
  init(context: NSManagedObjectContext) {
    self.context = context
  }
    
  private func _fetchOneByIdRequest(id: UUID) -> NSFetchRequest<AppEntity> {
    let request: NSFetchRequest<AppEntity> = AppEntity.fetchRequest()
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    request.fetchLimit = 1
    
    return request
  }
  
  func fetchById(id: UUID) async throws -> AppEntity? {
    return try await context.perform { [context] in try context.fetch(self._fetchOneByIdRequest(id: id)).first }
  }

  func fetchAll() async throws -> [AppEntity] {
    let request: NSFetchRequest<AppEntity> = AppEntity.fetchRequest()
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func fetchByWorkspaceId(workspaceId: UUID) async throws -> [AppEntity] {
    let request: NSFetchRequest<AppEntity> = AppEntity.fetchRequest()
    request.predicate = NSPredicate(
      format: "workspaceId == %@",
      workspaceId as CVarArg,
    )
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func findByName(
    name: String,
    workspaceId: UUID,
    appPlatformId: String
  ) async throws -> [AppEntity] {
    let request: NSFetchRequest<AppEntity> = AppEntity.fetchRequest()
    request.predicate = NSPredicate(
      format: "name == %@ and workspaceId == %@ and appPlatformId == %@",
      name as CVarArg,
      workspaceId as CVarArg,
      appPlatformId as CVarArg
    )
    return try await context.perform { [context] in try context.fetch(request) }
  }
  
  func create(
    name: String, description: String?,
    workspaceId: UUID,
    appPlatformId: String
  ) async throws -> WSAppDTO {
    return try await context.perform { [context] in
      let doc = AppEntity(context: context)
      doc.id = UUID(); doc.name = name; doc.desc = description ?? ""
      doc.appPlatformId = appPlatformId; doc.workspaceId = workspaceId
      doc.createdAt = Date(); doc.updatedAt = Date(); doc.lastAccessed = Date()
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
  
  func saveAccessTime(id: UUID) async throws {
    try await context.perform { [context] in
      guard let doc = try context.fetch(self._fetchOneByIdRequest(id: id)).first else { return }
      let now = Date()
      doc.lastAccessed = now
      try context.save()
    }
  }
}
