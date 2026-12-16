//
//  GitHubUpdateCheckUsecase.swift
//  Replcat
//

import Foundation

struct AppUpdateCheckResult: Sendable {
  let currentVersion: String
  let latestTag: String
  let releaseTitle: String
  let releasePageURL: URL
  let downloadURL: URL?
  let isUpdateAvailable: Bool
}

enum AppUpdateCheckError: LocalizedError {
  case invalidResponse
  case noPublishedRelease

  var errorDescription: String? {
    switch self {
    case .invalidResponse:
      return "Couldn't read the latest release from GitHub."
    case .noPublishedRelease:
      return "No GitHub release is published yet for this app."
    }
  }
}

final class GitHubUpdateCheckUsecase: Sendable {
  private let session: URLSession

  init(session: URLSession = .shared) {
    self.session = session
  }

  func checkForUpdates() async throws -> AppUpdateCheckResult {
    var request = URLRequest(url: ReplcatGitHubDistribution.latestReleaseAPIURL)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    request.setValue("Replcat", forHTTPHeaderField: "User-Agent")

    let (data, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse, (200 ... 299).contains(http.statusCode) else {
      if (response as? HTTPURLResponse)?.statusCode == 404 {
        throw AppUpdateCheckError.noPublishedRelease
      }
      throw AppUpdateCheckError.invalidResponse
    }

    let release = try JSONDecoder().decode(GitHubReleaseResponse.self, from: data)
    guard let releasePage = URL(string: release.htmlURL) else {
      throw AppUpdateCheckError.invalidResponse
    }

    let dmgURL = release.assets
      .first(where: { $0.name == ReplcatGitHubDistribution.dmgAssetName })
      .flatMap { URL(string: $0.browserDownloadURL) }

    let current = AppVersion.marketing
    let isNewer = Self.isRemoteVersionNewer(tag: release.tagName, thanAppVersion: current)

    return AppUpdateCheckResult(
      currentVersion: current,
      latestTag: release.tagName,
      releaseTitle: release.name?.isEmpty == false ? release.name! : release.tagName,
      releasePageURL: releasePage,
      downloadURL: dmgURL,
      isUpdateAvailable: isNewer
    )
  }

  /// Supports tags like `alpha-0.2.0` or legacy `pre-beta-0.2.0` vs app marketing version `0.1`.
  static func isRemoteVersionNewer(tag: String, thanAppVersion current: String) -> Bool {
    compare(versionTuple(tag), versionTuple(current)) == .orderedDescending
  }

  private static func versionTuple(_ raw: String) -> [Int] {
    let stripped = raw
      .replacingOccurrences(of: #"^[vV]"#, with: "", options: .regularExpression)
      .replacingOccurrences(of: #"^(alpha|pre-beta)-"#, with: "", options: .regularExpression)
    return stripped
      .split { $0 == "." || $0 == "-" }
      .compactMap { Int($0) }
  }

  private static func compare(_ lhs: [Int], _ rhs: [Int]) -> ComparisonResult {
    let count = max(lhs.count, rhs.count, 1)
    for index in 0 ..< count {
      let l = index < lhs.count ? lhs[index] : 0
      let r = index < rhs.count ? rhs[index] : 0
      if l < r { return .orderedAscending }
      if l > r { return .orderedDescending }
    }
    return .orderedSame
  }
}

private struct GitHubReleaseResponse: Decodable {
  struct Asset: Decodable {
    let name: String
    let browserDownloadURL: String

    enum CodingKeys: String, CodingKey {
      case name
      case browserDownloadURL = "browser_download_url"
    }
  }

  let tagName: String
  let name: String?
  let htmlURL: String
  let assets: [Asset]

  enum CodingKeys: String, CodingKey {
    case tagName = "tag_name"
    case name
    case htmlURL = "html_url"
    case assets
  }
}