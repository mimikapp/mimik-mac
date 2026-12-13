//
//  MimikTermsPreferencesTests.swift
//  MimikTests
//

import XCTest
@testable import Mimik

final class MimikTermsPreferencesTests: XCTestCase {
  private let defaultsKey = "mimik.legal.acceptedTermsVersion"

  override func tearDown() {
    UserDefaults.standard.removeObject(forKey: defaultsKey)
    super.tearDown()
  }

  func testNotAcceptedByDefault() {
    UserDefaults.standard.removeObject(forKey: defaultsKey)
    XCTAssertFalse(MimikTermsPreferences.hasAcceptedCurrentTerms)
  }

  func testAcceptCurrentVersion() {
    MimikTermsPreferences.acceptCurrentTerms()
    XCTAssertEqual(MimikTermsPreferences.acceptedVersion, MimikTerms.currentVersion)
    XCTAssertTrue(MimikTermsPreferences.hasAcceptedCurrentTerms)
  }
}