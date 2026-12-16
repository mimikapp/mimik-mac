import Foundation

/// A bounded-memory representation of one staged import record. Decisions are
/// persisted independently from the review UI so very large imports do not
/// require retaining the entire file in SwiftUI state.
struct AppTranslationImportStagedRecord: Codable, Identifiable, Sendable {
  enum Status: String, Codable, Sendable { case new, conflict, unchanged }
  enum Decision: String, Codable, Sendable { case insert, override, keep, skip }

  let id: UUID
  let sourcePath: String
  let importedValue: String
  let workspaceKeyId: UUID?
  let status: Status
  var decisionsByApp: [UUID: Decision]
}

struct AppTranslationImportStagingPage: Sendable {
  let records: [AppTranslationImportStagedRecord]
  let totalCount: Int
  let offset: Int
}
