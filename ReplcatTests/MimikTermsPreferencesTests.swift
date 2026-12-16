//
//  ReplcatTermsPreferencesTests.swift
//  ReplcatTests
//

import XCTest
@testable import Replcat

final class ReplcatTermsPreferencesTests: XCTestCase {
  private let defaultsKey = "replcat.legal.acceptedTermsVersion"

  override func tearDown() {
    UserDefaults.standard.removeObject(forKey: defaultsKey)
    super.tearDown()
  }

  func testNotAcceptedByDefault() {
    UserDefaults.standard.removeObject(forKey: defaultsKey)
    XCTAssertFalse(ReplcatTermsPreferences.hasAcceptedCurrentTerms)
  }

  func testAcceptCurrentVersion() {
    ReplcatTermsPreferences.acceptCurrentTerms()
    XCTAssertEqual(ReplcatTermsPreferences.acceptedVersion, ReplcatTerms.currentVersion)
    XCTAssertTrue(ReplcatTermsPreferences.hasAcceptedCurrentTerms)
  }
}