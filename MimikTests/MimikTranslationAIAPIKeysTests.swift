import XCTest
@testable import Mimik

final class MimikTranslationAIAPIKeysTests: XCTestCase {
  func testNormalizeStripsBearerPrefixAndQuotes() {
    XCTAssertEqual(MimikTranslationAIAPIKeys.normalize("  Bearer sk-abc  "), "sk-abc")
    XCTAssertEqual(MimikTranslationAIAPIKeys.normalize("Bearer Bearer sk-abc"), "sk-abc")
    XCTAssertEqual(MimikTranslationAIAPIKeys.normalize("\"sk-abc\""), "sk-abc")
  }
}