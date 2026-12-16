//
//  AppTranslationImportReviewStoreTests.swift
//  ReplcatTests
//

import XCTest
@testable import Replcat

@MainActor
final class AppTranslationImportReviewStoreTests: XCTestCase {
  func testToggleAppUpdatesPlanAndRevision() {
    let appA = UUID()
    let appB = UUID()
  var plan = AppTranslationImportPlan(
      workspaceId: UUID(),
      lang: "en",
      format: .json,
      apps: [
        AppTranslationImportAppOption(id: appA, name: "A"),
        AppTranslationImportAppOption(id: appB, name: "B"),
      ],
      rows: [
        AppTranslationImportRow(
          pathSegments: ["key"],
          keyId: UUID(),
          importedValue: "x",
          appTargets: [
            AppTranslationImportTarget(
              appId: appA,
              appName: "A",
              localValue: "",
              status: .newValue,
              isSelected: true,
              resolution: .keepLocal
            ),
            AppTranslationImportTarget(
              appId: appB,
              appName: "B",
              localValue: "",
              status: .newValue,
              isSelected: true,
              resolution: .keepLocal
            ),
          ]
        ),
      ]
    )
    let store = AppTranslationImportReviewStore(plan: plan)
    let revisionBefore = store.revision
    store.toggleApp(appA)
    XCTAssertEqual(store.revision, revisionBefore + 1)
    XCTAssertFalse(store.isAppEnabled(appA))
    XCTAssertEqual(store.plan.applyCount, 1)
  }
}