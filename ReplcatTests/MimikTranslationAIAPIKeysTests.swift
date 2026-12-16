import XCTest
@testable import Replcat

final class ReplcatTranslationAIAPIKeysTests: XCTestCase {
  func testNormalizeStripsBearerPrefixAndQuotes() {
    XCTAssertEqual(ReplcatTranslationAIAPIKeys.normalize("  Bearer sk-abc  "), "sk-abc")
    XCTAssertEqual(ReplcatTranslationAIAPIKeys.normalize("Bearer Bearer sk-abc"), "sk-abc")
    XCTAssertEqual(ReplcatTranslationAIAPIKeys.normalize("\"sk-abc\""), "sk-abc")
  }
}