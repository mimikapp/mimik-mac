import XCTest
@testable import Replcat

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

  func testImportPlanApplyCountPerApp() {
    let keyId = UUID()
    let appA = UUID()
    let appB = UUID()
    let rows = [
      AppTranslationImportRow(
        pathSegments: ["greeting"],
        keyId: keyId,
        importedValue: "Hi",
        appTargets: [
          AppTranslationImportTarget(
            appId: appA,
            appName: "Android",
            localValue: "",
            status: .newValue,
            isSelected: true,
            resolution: .keepLocal
          ),
          AppTranslationImportTarget(
            appId: appB,
            appName: "iOS",
            localValue: "Hello",
            status: .conflict,
            isSelected: true,
            resolution: .useImported
          ),
        ]
      ),
    ]
    var plan = AppTranslationImportPlan(
      workspaceId: UUID(),
      lang: "en",
      format: .json,
      apps: [
        AppTranslationImportAppOption(id: appA, name: "Android"),
        AppTranslationImportAppOption(id: appB, name: "iOS"),
      ],
      rows: rows
    )
    XCTAssertEqual(plan.applyCount, 2)

    plan.setAppEnabled(appA, enabled: false)
    XCTAssertEqual(plan.applyCount, 1)
    XCTAssertFalse(plan.isAppEnabled(appA))
    XCTAssertTrue(plan.isAppEnabled(appB))
  }
}