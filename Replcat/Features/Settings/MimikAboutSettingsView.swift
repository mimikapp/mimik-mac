//
//  ReplcatAboutSettingsView.swift
//  Replcat
//

import AppKit
import SwiftUI

struct ReplcatAboutSettingsView: View {
  @State private var checkState: ViewState<AppUpdateCheckResult> = .idle()
  @State private var showReportIssueSheet = false
  @State private var showTermsSheet = false

  private let updateChecker = GitHubUpdateCheckUsecase()

  var body: some View {
    Form {
      Section {
        HStack(alignment: .top, spacing: 16) {
          appIcon
          VStack(alignment: .leading, spacing: 4) {
            Text("Replcat")
              .font(.title2.bold())
            Text("Alpha · macOS")
              .font(.subheadline)
              .foregroundStyle(.secondary)
            Text("Local-first workspace for app translations.")
              .font(.caption)
              .foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(.vertical, 4)

        LabeledContent("Version") {
          Text(AppVersion.marketing)
            .textSelection(.enabled)
        }
        LabeledContent("Build") {
          Text(AppVersion.build)
            .textSelection(.enabled)
        }
        LabeledContent("Full version") {
          Text(AppVersion.fullVersionString)
            .textSelection(.enabled)
        }
      }

      Section("This Mac") {
        LabeledContent("macOS") {
          Text(AppVersion.macOSVersionString)
        }
        if !AppVersion.bundleIdentifier.isEmpty {
          LabeledContent("Bundle ID") {
            Text(AppVersion.bundleIdentifier)
              .font(.caption)
              .textSelection(.enabled)
          }
        }
      }

      Section("Updates") {
        Text("New builds are published on GitHub Releases when an alpha tag is pushed.")
          .font(.caption)
          .foregroundStyle(.secondary)

        Button("Check for Updates…") {
          checkForUpdates()
        }
        .disabled(checkState.loading)

        if checkState.loading {
          ProgressView()
        }

        if let error = checkState.error {
          Text(error)
            .font(.caption)
            .foregroundStyle(.red)
        }

        if let result = checkState.data {
          updateResultView(result)
        }
      }

      Section("Legal") {
        if let accepted = ReplcatTermsPreferences.acceptedVersion {
          LabeledContent("Terms accepted") {
            Text(accepted)
              .foregroundStyle(.secondary)
          }
        }
        Button("View Terms of Use…") {
          showTermsSheet = true
        }
      }

      Section("Feedback") {
        Text("Bug reports open as GitHub issues with your Replcat version and macOS details attached.")
          .font(.caption)
          .foregroundStyle(.secondary)

        Button("Report an Issue…") {
          showReportIssueSheet = true
        }
      }

      Section("Links") {
        Link("GitHub — replcatapp/replcat-mac", destination: ReplcatGitHubDistribution.repositoryURL)
        Link("Releases & DMG downloads", destination: ReplcatGitHubDistribution.releasesPageURL)
        Link("All issues on GitHub", destination: ReplcatGitHubDistribution.issuesURL)
        Link("License (GPL-3.0)", destination: ReplcatGitHubDistribution.licenseURL)
      }
    }
    .formStyle(.grouped)
    .sheet(isPresented: $showReportIssueSheet) {
      ReplcatReportIssueSheet()
    }
    .sheet(isPresented: $showTermsSheet) {
      TermsReviewSheet()
    }
    .frame(minWidth: 480, minHeight: 440)
    .padding()
  }

  @ViewBuilder
  private var appIcon: some View {
    if let image = NSApplication.shared.applicationIconImage {
      Image(nsImage: image)
        .resizable()
        .interpolation(.high)
        .frame(width: 64, height: 64)
    }
  }

  @ViewBuilder
  private func updateResultView(_ result: AppUpdateCheckResult) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      if result.isUpdateAvailable {
        Text("Update available: \(result.releaseTitle)")
          .font(.subheadline.weight(.medium))
        Text("Installed \(AppVersion.fullVersionString) · Latest \(result.latestTag)")
          .font(.caption)
          .foregroundStyle(.secondary)
        HStack {
          Button("Download DMG") {
            openDownload(for: result)
          }
          Button("View release notes") {
            NSWorkspace.shared.open(result.releasePageURL)
          }
        }
      } else {
        Text("You're on the latest published release (\(result.latestTag)).")
          .font(.subheadline)
        Button("Open releases page") {
          NSWorkspace.shared.open(result.releasePageURL)
        }
      }
    }
  }

  private func checkForUpdates() {
    checkState = .loading()
    Task {
      do {
        let result = try await updateChecker.checkForUpdates()
        await MainActor.run {
          checkState = .success(data: result)
        }
      } catch {
        await MainActor.run {
          checkState = .failure(
            error: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
          )
        }
      }
    }
  }

  private func openDownload(for result: AppUpdateCheckResult) {
    if let url = result.downloadURL {
      NSWorkspace.shared.open(url)
    } else {
      NSWorkspace.shared.open(result.releasePageURL)
    }
  }
}

#Preview {
  ReplcatAboutSettingsView()
}