//
//  ReplcatGitHubDistribution.swift
//  Replcat
//

import Foundation

/// Where macOS builds are published today (GitHub Releases).
enum ReplcatGitHubDistribution {
  static let repository = "replcatapp/replcat-mac"
  static let dmgAssetName = "replcat.dmg"

  static var latestReleaseAPIURL: URL {
    URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!
  }

  static var repositoryURL: URL {
    URL(string: "https://github.com/\(repository)")!
  }

  static var releasesPageURL: URL {
    URL(string: "https://github.com/\(repository)/releases")!
  }

  static var issuesURL: URL {
    URL(string: "https://github.com/\(repository)/issues")!
  }

  static var licenseURL: URL {
    URL(string: "https://github.com/\(repository)/blob/main/LICENSE")!
  }
}