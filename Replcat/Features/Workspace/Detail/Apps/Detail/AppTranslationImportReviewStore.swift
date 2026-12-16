//
//  AppTranslationImportReviewStore.swift
//  Replcat
//

import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class AppTranslationImportReviewStore {
  var plan: AppTranslationImportPlan {
    didSet { revision &+= 1 }
  }

  /// Bumped on every plan replacement so SwiftUI refreshes nested struct edits.
  private(set) var revision = 0

  init(plan: AppTranslationImportPlan) {
    self.plan = plan
  }

  private func mutatePlan(_ transform: (inout AppTranslationImportPlan) -> Void) {
    var copy = plan
    transform(&copy)
    plan = copy
  }

  func isAppEnabled(_ appId: UUID) -> Bool {
    plan.isAppEnabled(appId)
  }

  func setAppEnabled(_ appId: UUID, enabled: Bool) {
    mutatePlan { $0.setAppEnabled(appId, enabled: enabled) }
  }

  func toggleApp(_ appId: UUID) {
    setAppEnabled(appId, enabled: !isAppEnabled(appId))
  }

  func bindingForApp(_ appId: UUID) -> Binding<Bool> {
    Binding(
      get: { [self] in self.isAppEnabled(appId) },
      set: { [self] in self.setAppEnabled(appId, enabled: $0) }
    )
  }

  func toggleTarget(rowId: String, appId: UUID) {
    mutatePlan { plan in
      guard let rowIndex = plan.rows.firstIndex(where: { $0.id == rowId }) else { return }
      guard let targetIndex = plan.rows[rowIndex].appTargets.firstIndex(where: { $0.appId == appId })
      else { return }
      plan.rows[rowIndex].appTargets[targetIndex].isSelected.toggle()
    }
  }

  func bindingForTarget(rowId: String, appId: UUID) -> Binding<Bool> {
    Binding(
      get: { [self] in
        self.plan.rows.first(where: { $0.id == rowId })?.appTargets.first(where: { $0.appId == appId })?.isSelected ?? false
      },
      set: { [self] newValue in
        self.mutatePlan { plan in
          guard let rowIndex = plan.rows.firstIndex(where: { $0.id == rowId }),
                let targetIndex = plan.rows[rowIndex].appTargets.firstIndex(where: { $0.appId == appId }) else { return }
          plan.rows[rowIndex].appTargets[targetIndex].isSelected = newValue
        }
      }
    )
  }

  func bindingForTargetLegacy(rowId: String, appId: UUID) -> Binding<Bool> {
    Binding(
      get: { [self] in
        self.plan.rows.first(where: { $0.id == rowId })?
          .appTargets.first(where: { $0.appId == appId })?.isSelected ?? false
      },
      set: { [self] newValue in
        self.mutatePlan { plan in
          guard let rowIndex = plan.rows.firstIndex(where: { $0.id == rowId }) else { return }
          guard let targetIndex = plan.rows[rowIndex].appTargets.firstIndex(where: { $0.appId == appId })
          else { return }
          plan.rows[rowIndex].appTargets[targetIndex].isSelected = newValue
        }
      }
    )
  }

  func setTargetResolution(
    rowId: String,
    appId: UUID,
    resolution: AppTranslationImportResolution
  ) {
    mutatePlan { plan in
      guard let rowIndex = plan.rows.firstIndex(where: { $0.id == rowId }) else { return }
      guard let targetIndex = plan.rows[rowIndex].appTargets.firstIndex(where: { $0.appId == appId })
      else { return }
      plan.rows[rowIndex].appTargets[targetIndex].resolution = resolution
    }
  }

  func bindingForTargetResolution(rowId: String, appId: UUID) -> Binding<AppTranslationImportResolution> {
    Binding(
      get: { [self] in
        self.plan.rows.first(where: { $0.id == rowId })?
          .appTargets.first(where: { $0.appId == appId })?.resolution ?? .keepLocal
      },
      set: { [self] in self.setTargetResolution(rowId: rowId, appId: appId, resolution: $0) }
    )
  }

  func applyBulkConflictResolution(_ resolution: AppTranslationImportResolution) {
    mutatePlan { $0.applyBulkConflictResolution(resolution) }
  }
}
