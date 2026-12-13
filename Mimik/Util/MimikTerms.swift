//
//  MimikTerms.swift
//  Mimik
//

import Foundation

enum MimikTerms {
  /// Bump when `terms-and-conditions.md` changes materially; users must re-accept.
  static let currentVersion = "2026.12.1"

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
    # Mimik Terms of Use

    Version \(currentVersion)

    The bundled terms document could not be loaded. See \
    \(MimikGitHubDistribution.repositoryURL.absoluteString) for the latest Terms.
    """
  }
}

enum MimikTermsPreferences {
  private static let acceptedVersionKey = "mimik.legal.acceptedTermsVersion"

  static var acceptedVersion: String? {
    UserDefaults.standard.string(forKey: acceptedVersionKey)
  }

  static var hasAcceptedCurrentTerms: Bool {
    acceptedVersion == MimikTerms.currentVersion
  }

  static func acceptCurrentTerms() {
    UserDefaults.standard.set(MimikTerms.currentVersion, forKey: acceptedVersionKey)
  }
}