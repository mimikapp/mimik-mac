//
//  TranslationsNavigator.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 19/10/26.
//

import Foundation

/// Local, tab-scoped navigation for the Translations tab.
///
/// Pushing nested groups / edit-key through the app-wide
/// `AppNavigationRouter` would replace the whole `WorkspaceDetailScreen`
/// (sidebar included), since that router drives the single app-level
/// `NavigationStack` declared in `AppNavigationView`. This navigator instead
/// backs a `NavigationStack` embedded *inside* the Translations tab's own
/// detail content (see `WSTranslationsScreen`), so drilling into a subgroup
/// keeps the workspace sidebar (Dashboard/Apps/Languages/...) visible the
/// whole time, instead of covering it with a full-screen push.
@Observable
class TranslationsNavigator {
  var path: [Route.WorkspaceRoute.TranslationsRoute] = []

  /// Retain the job owner across route changes, including Back and reopening.
  var aiTranslationJob: TrslnGroupDetailViewModel?

  func showAITranslation() {
    guard currentScreen != .aiTranslation else { return }
    push(to: .aiTranslation)
  }

  func startAITranslation(
    owner: TrslnGroupDetailViewModel,
    workspaceId: UUID,
    groupId: UUID,
    mode: AITranslationFillMode
  ) {
    if aiTranslationJob?.bulkAITranslateResult.loading != true {
      aiTranslationJob = owner
      owner.bulkTranslateWithAI(workspaceId: workspaceId, groupId: groupId, mode: mode)
    }
    showAITranslation()
  }

  /// Import review UI (presented at tab root — not via `.sheet` on nested scroll content).
  var importReview: ImportTranslationReviewSheet?
  var isApplyingImport = false
  /// Bumped after a successful import so group screens reload keys.
  var contentRefreshToken = 0

  func push(to route: Route.WorkspaceRoute.TranslationsRoute) {
    path.append(route)
  }

  func pop() {
    guard !path.isEmpty else { return }
    path.removeLast()
  }

  /// Pops multiple levels at once, e.g. jumping back several steps via a
  /// breadcrumb tap instead of one screen at a time.
  func pop(times: Int) {
    guard times > 0, !path.isEmpty else { return }
    path.removeLast(min(times, path.count))
  }

  func popToRoot() {
    path.removeAll()
  }

  var currentScreen: Route.WorkspaceRoute.TranslationsRoute? {
    path.last
  }
}
