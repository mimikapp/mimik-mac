import CoreData
import Foundation

/// Durable, paged staging store for large translation imports. All managed
/// object access is confined to the supplied background context.
final class AppTranslationImportStagingStore {
  private let context: NSManagedObjectContext

  init(context: NSManagedObjectContext) { self.context = context }

  func append(jobId: UUID, record: AppTranslationImportStagedRecord) async throws {
    try await context.perform { [context] in
      let entity = TranslationImportRecordEntity(context: context)
      entity.id = record.id; entity.jobId = jobId; entity.sourcePath = record.sourcePath
      entity.importedValue = record.importedValue; entity.workspaceKeyId = record.workspaceKeyId
      entity.status = record.status.rawValue
      entity.decisionsJSON = try JSONEncoder().encode(record.decisionsByApp)
    }
  }

  func save() async throws { try await context.perform { [context] in if context.hasChanges { try context.save() } } }

  func page(jobId: UUID, offset: Int, limit: Int) async throws -> AppTranslationImportStagingPage {
    try await context.perform { [context] in
      let request: NSFetchRequest<TranslationImportRecordEntity> = TranslationImportRecordEntity.fetchRequest()
      request.predicate = NSPredicate(format: "jobId == %@", jobId as CVarArg)
      request.sortDescriptors = [NSSortDescriptor(key: "sourcePath", ascending: true)]
      request.fetchOffset = max(0, offset); request.fetchLimit = max(1, limit); request.fetchBatchSize = max(1, limit)
      let records = try context.fetch(request).map { entity in
        AppTranslationImportStagedRecord(
          id: entity.id ?? UUID(), sourcePath: entity.sourcePath ?? "", importedValue: entity.importedValue ?? "",
          workspaceKeyId: entity.workspaceKeyId,
          status: AppTranslationImportStagedRecord.Status(rawValue: entity.status ?? "new") ?? .new,
          decisionsByApp: (try? JSONDecoder().decode([UUID: AppTranslationImportStagedRecord.Decision].self, from: entity.decisionsJSON ?? Data())) ?? [:]
        )
      }
      let countRequest: NSFetchRequest<TranslationImportRecordEntity> = TranslationImportRecordEntity.fetchRequest()
      countRequest.predicate = request.predicate
      return AppTranslationImportStagingPage(records: records, totalCount: try context.count(for: countRequest), offset: offset)
    }
  }
}
