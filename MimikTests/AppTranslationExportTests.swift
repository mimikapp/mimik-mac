import XCTest
@testable import Mimik

final class AppTranslationExportTests: XCTestCase {
  func testXMLRejectsSanitizedNameCollision() {
    let entries: [(path: [String], value: String)] = [
      (["settings", "account-name"], "A"),
      (["settings", "account_name"], "B"),
    ]

    XCTAssertThrowsError(try ExportAppTranslationsUsecase.validate(entries: entries, format: .xml)) {
      XCTAssertEqual($0 as? AppTranslationExportError,
                     .conflictingPath("settings › account_name"))
    }
  }

  func testJSONRejectsScalarObjectCollision() {
    let entries: [(path: [String], value: String)] = [
      (["settings"], "A"),
      (["settings", "title"], "B"),
    ]

    XCTAssertThrowsError(try ExportAppTranslationsUsecase.validate(entries: entries, format: .json)) {
      XCTAssertEqual($0 as? AppTranslationExportError, .conflictingPath("settings"))
    }
  }

  func testStringsRejectsDuplicateKey() {
    let entries: [(path: [String], value: String)] = [
      (["account\"name"], "A"),
      (["account\"name"], "B"),
    ]

    XCTAssertThrowsError(try ExportAppTranslationsUsecase.validate(entries: entries, format: .strings))
  }
}
