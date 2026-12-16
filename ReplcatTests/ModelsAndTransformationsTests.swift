import CoreData
import XCTest
@testable import Replcat

final class ModelsAndTransformationsTests: XCTestCase {
  func testAuthorParsingUsesNameAndFallsBackForMalformedJSON() {
    XCTAssertEqual(ParseAuthorDTO(from: #"{"name":"Fayaz"}"#).name, "Fayaz")
    XCTAssertEqual(ParseAuthorDTO(from: "not-json").name, "Unknown")
  }

  func testUUIDArrayTransformerRoundTripsAndRejectsInvalidInput() throws {
    let transformer = UUIDArrayTransformer()
    let values = [UUID(), UUID()]
    let encoded = try XCTUnwrap(transformer.transformedValue(values) as? Data)
    XCTAssertEqual(transformer.reverseTransformedValue(encoded) as? [UUID], values)
    XCTAssertNil(transformer.transformedValue("not UUIDs"))
    XCTAssertNil(transformer.reverseTransformedValue(Data("not-json".utf8)))
  }

  func testSnapshotCodecRoundTripsISO8601AndIgnoresExportTimestamp() throws {
    let original = makeSnapshot()
    let encoded = try WorkspaceSnapshotCodec.encode(original)
    let decoded = try WorkspaceSnapshotCodec.decode(data: encoded)
    XCTAssertEqual(decoded, original)

    let differentTimestamp = WorkspaceSnapshotFile(
      schemaVersion: original.schemaVersion,
      format: original.format,
      exportedAt: Date(timeIntervalSince1970: 99),
      workspace: original.workspace,
      languages: original.languages,
      apps: original.apps,
      translationGroups: original.translationGroups,
      translationKeys: original.translationKeys,
      translationValues: original.translationValues
    )
    XCTAssertTrue(original.equalsIgnoringExportTimestamp(differentTimestamp))
    XCTAssertNotEqual(original, differentTimestamp)
  }

  func testSnapshotValidationAcceptsValidRelationships() throws {
    XCTAssertNoThrow(try makeSnapshot().validateForImport())
  }

  func testSnapshotValidationRejectsBrokenReferencesAndDuplicateLanguages() {
    var snapshot = makeSnapshot()
    let missingGroup = UUID()
    snapshot = WorkspaceSnapshotFile(
      schemaVersion: snapshot.schemaVersion,
      format: snapshot.format,
      exportedAt: snapshot.exportedAt,
      workspace: snapshot.workspace,
      languages: snapshot.languages,
      apps: snapshot.apps,
      translationGroups: snapshot.translationGroups,
      translationKeys: [WorkspaceTranslationKeyExportRecord(
        id: UUID(), key: "broken", author: "", groupId: missingGroup,
        excludedAppIds: [], createdAt: Date(), updatedAt: Date()
      )],
      translationValues: []
    )
    XCTAssertThrowsError(try snapshot.validateForImport()) { error in
      guard case .brokenKeyGroupReference(missingGroup) = error as? WorkspaceSnapshotError else {
        return XCTFail("Expected broken group reference, got \(error)")
      }
    }

    let duplicateLanguage = WorkspaceLanguageExportRecord(
      id: UUID(), code: "en", active: true, author: "", createdAt: Date(), updatedAt: Date()
    )
    let duplicate = WorkspaceSnapshotFile(
      schemaVersion: snapshot.schemaVersion,
      format: snapshot.format,
      exportedAt: snapshot.exportedAt,
      workspace: snapshot.workspace,
      languages: snapshot.languages + [duplicateLanguage],
      apps: snapshot.apps,
      translationGroups: snapshot.translationGroups,
      translationKeys: [],
      translationValues: []
    )
    XCTAssertThrowsError(try duplicate.validateForImport()) { error in
      guard case .duplicateLanguageCodes = error as? WorkspaceSnapshotError else {
        return XCTFail("Expected duplicate language error, got \(error)")
      }
    }
  }

  func testFingerprintIsStableForDictionaryOrderingAndChangesWithContent() {
    let first = WorkspaceContentFingerprint.aggregateHash(fileHashes: ["b": "2", "a": "1"])
    let reordered = WorkspaceContentFingerprint.aggregateHash(fileHashes: ["a": "1", "b": "2"])
    let changed = WorkspaceContentFingerprint.aggregateHash(fileHashes: ["a": "changed", "b": "2"])

    XCTAssertEqual(first, reordered)
    XCTAssertNotEqual(first, changed)
    XCTAssertEqual(WorkspaceContentFingerprint.sha256Hex(Data()), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
  }

  private func makeSnapshot() -> WorkspaceSnapshotFile {
    let now = Date(timeIntervalSince1970: 1)
    let workspaceID = UUID()
    let languageID = UUID()
    let groupID = UUID()
    let keyID = UUID()
    return WorkspaceSnapshotFile(
      schemaVersion: ReplcatWorkspaceExportSchema.currentVersion,
      format: ReplcatWorkspaceExportSchema.formatIdentifier,
      exportedAt: now,
      workspace: WorkspaceExportRecord(
        id: workspaceID, name: "Demo", description: "", defaultLanguageCode: "en",
        createdAt: now, updatedAt: now, lastAccessed: now
      ),
      languages: [WorkspaceLanguageExportRecord(
        id: languageID, code: "en", active: true, author: "", createdAt: now, updatedAt: now
      )],
      apps: [],
      translationGroups: [WorkspaceTranslationGroupExportRecord(
        id: groupID, key: "root", parentGroupId: nil, createdAt: now, updatedAt: now
      )],
      translationKeys: [WorkspaceTranslationKeyExportRecord(
        id: keyID, key: "title", author: "", groupId: groupID, excludedAppIds: [], createdAt: now, updatedAt: now
      )],
      translationValues: [WorkspaceTranslationValueExportRecord(
        id: UUID(), keyId: keyID, languageCode: "en", value: "Title", approved: false,
        approvedBy: "", translatedBy: "", appId: nil, createdAt: now, updatedAt: now
      )]
    )
  }
}
