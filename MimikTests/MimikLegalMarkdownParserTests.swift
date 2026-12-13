//
//  MimikLegalMarkdownParserTests.swift
//  MimikTests
//

import XCTest
@testable import Mimik

final class MimikLegalMarkdownParserTests: XCTestCase {
  func testParsesHeadingsAndDivider() {
    let blocks = MimikLegalMarkdownParser.parse(
      """
      # Title

      ## Section

      ---

      Paragraph one.
      """
    )
    XCTAssertEqual(blocks.count, 4)
    XCTAssertEqual(blocks[0], .title("Title"))
    XCTAssertEqual(blocks[1], .heading("Section"))
    XCTAssertEqual(blocks[2], .divider)
    XCTAssertEqual(blocks[3], .paragraph("Paragraph one."))
  }

  func testParsesBullets() {
    let blocks = MimikLegalMarkdownParser.parse(
      """
      - First **bold**
      - Second
      """
    )
    XCTAssertEqual(blocks, [
      .bullet("First **bold**"),
      .bullet("Second"),
    ])
  }
}