//
//  ReplcatTerms.swift
//  Replcat
//

import Foundation

enum ReplcatTerms {
  /// Bump when `terms-and-conditions.md` changes materially; users must re-accept.
  static let currentVersion = "2026.12.15"

  static var markdown: String {
    if let url = Bundle.main.url(
      forResource: "terms-and-conditions",
      withExtension: "md",
      subdirectory: "Legal"
    ) ?? Bundle.main.url(forResource: "terms-and-conditions", withExtension: "md"),
       let text = try? String(contentsOf: url, encoding: .utf8),
       !text.isEmpty
    {
      return text
    }
    return """
    # Replcat Terms of Use

    Version \(currentVersion)

    The bundled terms document could not be loaded. See \(ReplcatGitHubDistribution.repositoryURL.absoluteString) for the latest Terms.
    """
  }
}

enum ReplcatTermsPreferences {
  private static let acceptedVersionKey = "replcat.legal.acceptedTermsVersion"

  static var acceptedVersion: String? {
    UserDefaults.standard.string(forKey: acceptedVersionKey)
  }

  static var hasAcceptedCurrentTerms: Bool {
    acceptedVersion == ReplcatTerms.currentVersion
  }

  static func acceptCurrentTerms() {
    UserDefaults.standard.set(ReplcatTerms.currentVersion, forKey: acceptedVersionKey)
  }
}
