import XCTest
@testable import Replcat

final class WorkspaceSnapshotAndSyncTests: XCTestCase {
  func testValidationRejectsUnsupportedSchemaAndUnknownFormat() {
    let valid = makeSnapshot()
    let unsupported = WorkspaceSnapshotFile(
      schemaVersion: ReplcatWorkspaceExportSchema.currentVersion + 1,
      format: valid.format,
      exportedAt: valid.exportedAt,
      workspace: valid.workspace,
      languages: valid.languages,
      apps: valid.apps,
      translationGroups: valid.translationGroups,
      translationKeys: valid.translationKeys,
      translationValues: valid.translationValues
    )
    XCTAssertThrowsError(try unsupported.validateForImport()) { error in
      guard case .unsupportedSchema = error as? WorkspaceSnapshotError else { return XCTFail("Unexpected error: \(error)") }
    }

    let unknownFormat = WorkspaceSnapshotFile(
      schemaVersion: valid.schemaVersion,
      format: "unknown",
      exportedAt: valid.exportedAt,
      workspace: valid.workspace,
      languages: valid.languages,
      apps: valid.apps,
      translationGroups: valid.translationGroups,
      translationKeys: valid.translationKeys,
      translationValues: valid.translationValues
    )
    XCTAssertThrowsError(try unknownFormat.validateForImport()) { error in
      guard case .unknownFormat("unknown") = error as? WorkspaceSnapshotError else { return XCTFail("Unexpected error: \(error)") }
    }
  }

  func testMergerAcceptsIndependentLocalAndRemoteEdits() throws {
    let workspaceID = UUID(), groupID = UUID(), keyID = UUID(), languageID = UUID()
    let base = makeSnapshot(value: "Base", workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)
    let local = makeSnapshot(value: "Local", workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)
    let remote = makeSnapshot(value: "Base", addLanguage: true, workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)

    let result = try WorkspaceSnapshotMerger.merge(base: base, local: local, remote: remote)
    XCTAssertEqual(result.snapshot.translationValues.first?.value, "Local")
    XCTAssertEqual(result.snapshot.languages.count, 2)
    XCTAssertTrue(result.summary.incoming.contains { $0.kind == "Language" })
    XCTAssertTrue(result.summary.kept.contains { $0.kind == "Translation" })
  }

  func testMergerRejectsSameFieldChangedDifferently() {
    let workspaceID = UUID(), groupID = UUID(), keyID = UUID(), languageID = UUID()
    let base = makeSnapshot(value: "Base", workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)
    let local = makeSnapshot(value: "Local", workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)
    let remote = makeSnapshot(value: "Remote", workspaceID: workspaceID, groupID: groupID, keyID: keyID, languageID: languageID)

    XCTAssertThrowsError(try WorkspaceSnapshotMerger.merge(base: base, local: local, remote: remote)) { error in
      XCTAssertNotNil(error)
    }
  }

  func testFingerprintIsStableAndManifestCarriesSnapshotMetadata() throws {
    let snapshot = makeSnapshot()
    let hashes = ["workspace.json": "abc", "keys/key.json": "def"]
    let plan = RepositorySnapshotPlan(
      snapshot: snapshot,
      fileHashes: hashes,
      contentHash: WorkspaceContentFingerprint.aggregateHash(fileHashes: hashes)
    )
    let manifest = plan.manifest
    XCTAssertEqual(manifest.workspaceId, snapshot.workspace.id)
    XCTAssertEqual(manifest.fileHashes, hashes)
    XCTAssertEqual(manifest.format, snapshot.format)
    XCTAssertEqual(manifest.contentHash, plan.contentHash)
  }

  func testSyncSummaryHeadlineReflectsIncomingCount() {
    var summary = WorkspaceSyncSummary()
    XCTAssertEqual(summary.headline, "Already up to date")
    summary.incoming = [SyncChange(kind: "Key", action: .added, title: "title", before: nil, after: "title")]
    XCTAssertEqual(summary.headline, "1 change from Git")
    summary.incoming.append(contentsOf: summary.incoming)
    XCTAssertEqual(summary.headline, "2 changes from Git")
  }

  private func makeSnapshot(value: String = "Title", addLanguage: Bool = false, workspaceID: UUID = UUID(), groupID: UUID = UUID(), keyID: UUID = UUID(), languageID: UUID = UUID()) -> WorkspaceSnapshotFile {
    let now = Date(timeIntervalSince1970: 1)
    var languages = [WorkspaceLanguageExportRecord(id: languageID, code: "en", active: true, author: "", createdAt: now, updatedAt: now)]
    if addLanguage {
      languages.append(.init(id: UUID(), code: "fr", active: true, author: "", createdAt: now, updatedAt: now))
    }
    return WorkspaceSnapshotFile(
      schemaVersion: ReplcatWorkspaceExportSchema.currentVersion,
      format: ReplcatWorkspaceExportSchema.formatIdentifier,
      exportedAt: now,
      workspace: .init(id: workspaceID, name: "Shop", description: "", defaultLanguageCode: "en", createdAt: now, updatedAt: now, lastAccessed: now),
      languages: languages,
      apps: [],
      translationGroups: [.init(id: groupID, key: "root", parentGroupId: nil, createdAt: now, updatedAt: now)],
      translationKeys: [.init(id: keyID, key: "title", author: "", groupId: groupID, excludedAppIds: [], createdAt: now, updatedAt: now)],
      translationValues: [.init(id: UUID(), keyId: keyID, languageCode: "en", value: value, approved: false, approvedBy: "", translatedBy: "", appId: nil, createdAt: now, updatedAt: now)]
    )
  }
}
