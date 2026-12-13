import XCTest
@testable import Mimik

final class AppTranslationImportTests: XCTestCase {

  func testAndroidResourceNameMatchesExportShape() {
    XCTAssertEqual(
      AppTranslationPathing.androidResourceName(from: ["profile", "firstName"]),
      "profile_firstName"
    )
    XCTAssertEqual(
      AppTranslationPathing.androidResourceName(from: ["2fa", "code"]),
      "_2fa_code"
    )
  }

  func testDisplayPathUsesGroupSeparator() {
    XCTAssertEqual(
      AppTranslationPathing.displayPath(["profile", "firstName"]),
      "profile › firstName"
    )
  }

  func testImportPlanApplyCount() {
    let keyId = UUID()
  let rows = [
      AppTranslationImportRow(
        pathSegments: ["a"],
        keyId: keyId,
        kind: .newValue,
        localValue: nil,
        importedValue: "1"
      ),
      AppTranslationImportRow(
        pathSegments: ["b"],
        keyId: keyId,
        kind: .conflict,
        localValue: "local",
        importedValue: "imported",
        resolution: .useImported
      ),
      AppTranslationImportRow(
        pathSegments: ["c"],
        keyId: keyId,
        kind: .conflict,
        localValue: "local",
        importedValue: "imported",
        resolution: .keepLocal
      ),
      AppTranslationImportRow(
        pathSegments: ["d"],
        keyId: nil,
        kind: .unmatched,
        localValue: nil,
        importedValue: "x"
      ),
    ]
    let plan = AppTranslationImportPlan(
      workspaceId: UUID(),
      appId: UUID(),
      lang: "en",
      format: .json,
      rows: rows
    )
    XCTAssertEqual(plan.applyCount, 2)
    XCTAssertEqual(plan.conflictCount, 2)
    XCTAssertEqual(plan.unmatchedCount, 1)
  }
}