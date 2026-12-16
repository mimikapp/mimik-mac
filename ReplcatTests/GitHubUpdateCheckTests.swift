//
//  GitHubUpdateCheckTests.swift
//  ReplcatTests
//

import XCTest
@testable import Replcat

final class GitHubUpdateCheckTests: XCTestCase {
  func testAlphaTagNewerThanMarketingVersion() {
    XCTAssertTrue(
      GitHubUpdateCheckUsecase.isRemoteVersionNewer(tag: "alpha-0.2.0", thanAppVersion: "0.1")
    )
    XCTAssertTrue(
      GitHubUpdateCheckUsecase.isRemoteVersionNewer(tag: "pre-beta-0.2.0", thanAppVersion: "0.1")
    )
  }

  func testSameVersionNotNewer() {
    XCTAssertFalse(
      GitHubUpdateCheckUsecase.isRemoteVersionNewer(tag: "pre-beta-0.1.0", thanAppVersion: "0.1")
    )
    XCTAssertFalse(
      GitHubUpdateCheckUsecase.isRemoteVersionNewer(tag: "v0.1", thanAppVersion: "0.1")
    )
  }

  func testOlderTagNotNewer() {
    XCTAssertFalse(
      GitHubUpdateCheckUsecase.isRemoteVersionNewer(tag: "pre-beta-0.1.0", thanAppVersion: "0.2")
    )
  }
}