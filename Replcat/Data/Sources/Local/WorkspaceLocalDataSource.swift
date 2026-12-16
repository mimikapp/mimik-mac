//
//  WorkspaceLocalSource.swift
//  Replcat
//
//  Created by Mohammad Fayaz on 05/06/25.
//

@preconcurrency import CoreData

final class WorkspaceLocalDataSource {
  private let context: NSManagedObjectContext
  
  init(context: NSManagedObjectContext) {
    self.context = context
  }
  
  private func _fetchOneByIdRequest(id: UUID) -> NSFetchRequest<WorkspaceEntity> {
    let request: NSFetchRequest<WorkspaceEntity> = WorkspaceEntity.fetchRequest()
    request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
    request.fetchLimit = 1
    
    return request
  }
  
  func fetchById(id: UUID) async throws -> WorkspaceEntity? {
    try await context.perform { [context] in
      try context.fetch(self._fetchOneByIdRequest(id: id)).first
    }
  }
  
  func fetchAll() async throws -> [WorkspaceEntity] {
    try await context.perform { [context] in
      try context.fetch(WorkspaceEntity.fetchRequest())
    }
  }
  
  func findByName(name: String) async throws -> [WorkspaceEntity] {
    try await context.perform { [context] in
      let request: NSFetchRequest<WorkspaceEntity> = WorkspaceEntity.fetchRequest()
      request.predicate = NSPredicate(format: "name == %@", name as CVarArg)
      return try context.fetch(request)
    }
  }
  
  func update(id: UUID, name: String, description: String?) async throws -> WorkspaceDTO? {
    try await context.perform { [context] in
      guard let doc = try context.fetch(self._fetchOneByIdRequest(id: id)).first else {
        return nil
      }
      doc.name = name
      doc.desc = description ?? ""
      doc.updatedAt = Date()
      if context.hasChanges {
        try context.save()
      }
      return doc.toDTO()
    }
  }

  func create(name: String, description: String?) async throws -> WorkspaceDTO {
    try await context.perform { [context] in
      let doc = WorkspaceEntity(context: context)
      doc.id = UUID()
      doc.name = name
      doc.desc = description ?? ""
      doc.createdAt = Date()
      doc.lastAccessed = Date()
      if context.hasChanges {
        try context.save()
      }
      return doc.toDTO()
    }
  }

  func delete(id: UUID) async throws {
    try await context.perform { [context] in
      let request = self._fetchOneByIdRequest(id: id)
      guard let workspace = try context.fetch(request).first else { return }

      // A failed save must undo this deletion without discarding other pending edits.
      context.processPendingChanges()
      let originalUndoManager = context.undoManager
      let deletionUndo = UndoManager()
      deletionUndo.groupsByEvent = false
      context.undoManager = deletionUndo
      defer { context.undoManager = originalUndoManager }
      deletionUndo.beginUndoGrouping()
      do {
        try Self.deleteWorkspaceContent(workspaceId: id, in: context)
        context.delete(workspace)
        context.processPendingChanges()
        try context.save()
        deletionUndo.endUndoGrouping()
      } catch {
        context.processPendingChanges()
        deletionUndo.endUndoGrouping()
        deletionUndo.undo()
        throw error
      }
    }
  }
  
  static func deleteWorkspaceContent(
    workspaceId: UUID,
    in context: NSManagedObjectContext
  ) throws {
    let keysRequest = NSFetchRequest<TranslationKeyEntity>(entityName: "TranslationKeyEntity")
    keysRequest.predicate = NSPredicate(format: "workspaceId == %@", workspaceId as CVarArg)
    let keys = try context.fetch(keysRequest)
    let keyIds = keys.compactMap(\.id)

    if !keyIds.isEmpty {
      let valuesRequest = NSFetchRequest<TranslationValueEntity>(entityName: "TranslationValueEntity")
      valuesRequest.predicate = NSPredicate(format: "keyId IN %@", keyIds)
      try context.fetch(valuesRequest).forEach { context.delete($0) }
    }

    keys.forEach { context.delete($0) }

    let groupsRequest = NSFetchRequest<TranslationGroupEntity>(entityName: "TranslationGroupEntity")
    groupsRequest.predicate = NSPredicate(format: "workspaceId == %@", workspaceId as CVarArg)
    try context.fetch(groupsRequest).forEach { context.delete($0) }

    let appsRequest = NSFetchRequest<AppEntity>(entityName: "AppEntity")
    appsRequest.predicate = NSPredicate(format: "workspaceId == %@", workspaceId as CVarArg)
    try context.fetch(appsRequest).forEach { context.delete($0) }

    let langsRequest = NSFetchRequest<WorkspaceLangEntity>(entityName: "WorkspaceLangEntity")
    langsRequest.predicate = NSPredicate(format: "workspaceId == %@", workspaceId as CVarArg)
    try context.fetch(langsRequest).forEach { context.delete($0) }
  }

  func saveAccessTime(id: UUID) async throws {
    try await context.perform { [context] in
      guard let doc = try context.fetch(self._fetchOneByIdRequest(id: id)).first else { return }
      doc.lastAccessed = Date()
      if context.hasChanges { try context.save() }
    }
  }

  func switchDefaultLang(id: UUID, lang: String) async throws -> WorkspaceDTO? {
    let request = _fetchOneByIdRequest(id: id)

    var result: WorkspaceDTO?

    try await context.perform { [weak context] in
      guard let doc = try context?.fetch(request).first else { return }

      doc.defLang = lang
      doc.updatedAt = Date()

      if context?.hasChanges == true {
        try context?.save()
      }

      result = doc.toDTO()
    }

    return result
  }

  func setVcsRootPath(id: UUID, path: String) async throws -> WorkspaceDTO? {
    let request = _fetchOneByIdRequest(id: id)
    var result: WorkspaceDTO?

    try await context.perform { [weak context] in
      guard let doc = try context?.fetch(request).first else { return }
      doc.vcsRootPath = path
      doc.updatedAt = Date()
      if context?.hasChanges == true {
        try context?.save()
      }
      result = doc.toDTO()
    }

    return result
  }

  func setVcsLastCommittedContentHash(id: UUID, hash: String?) async throws -> WorkspaceDTO? {
    let request = _fetchOneByIdRequest(id: id)
    var result: WorkspaceDTO?

    try await context.perform { [weak context] in
      guard let doc = try context?.fetch(request).first else { return }
      doc.vcsLastCommittedContentHash = hash
      doc.updatedAt = Date()
      if context?.hasChanges == true {
        try context?.save()
      }
      result = doc.toDTO()
    }

    return result
  }
}
