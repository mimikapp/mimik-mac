//
//  AppTranslationImportReviewView.swift
//  Mimik
//

import SwiftUI
import Flow

struct AppTranslationImportReviewView: View {
  @Binding var plan: AppTranslationImportPlan
  let isApplying: Bool
  let onCancel: () -> Void
  let onImport: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Review import")
        .font(.title2.bold())

      Text("Language: \(plan.lang)")
        .font(.caption)
        .foregroundStyle(.secondary)

      Text(summaryLine)
        .font(.subheadline)
        .foregroundStyle(.secondary)

      if !plan.apps.isEmpty {
        appScopeSection
      }

      if plan.conflictTargetCount > 0 {
        HStack(spacing: 10) {
          Button("Use imported for all conflicts") {
            var updated = plan
            updated.applyBulkConflictResolution(.useImported)
            plan = updated
          }
          Button("Keep in app for all conflicts") {
            var updated = plan
            updated.applyBulkConflictResolution(.keepLocal)
            plan = updated
          }
        }
        .buttonStyle(.borderless)
        .font(.caption.weight(.medium))
      }

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 12) {
          ForEach($plan.rows) { $row in
            rowView(row: $row)
            Divider()
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      HStack {
        Button("Cancel", action: onCancel)
        Spacer()
        Button(action: onImport) {
          if isApplying {
            ProgressView().controlSize(.small)
          } else {
            Text(importButtonTitle)
          }
        }
        .keyboardShortcut(.defaultAction)
        .disabled(isApplying || plan.applyCount == 0)
      }
    }
    .padding(24)
    .frame(minWidth: 560, idealWidth: 720, minHeight: 400, idealHeight: 560)
  }

  private var appScopeSection: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Target apps")
        .font(.headline)
      Text("All apps are selected by default. Turn an app off to skip it for every translation, or customize per key below.")
        .font(.caption)
        .foregroundStyle(.secondary)

      HFlow(
        horizontalAlignment: .leading,
        verticalAlignment: .center,
        horizontalSpacing: 12,
        verticalSpacing: 8
      ) {
        ForEach(plan.apps) { app in
          Toggle(isOn: appScopeBinding(appId: app.id)) {
            Text(app.name)
          }
          .toggleStyle(.checkbox)
        }
      }
    }
    .padding(12)
    .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
  }

  private var summaryLine: String {
    var parts: [String] = []
    if plan.newTargetCount > 0 { parts.append("\(plan.newTargetCount) new") }
    if plan.conflictTargetCount > 0 { parts.append("\(plan.conflictTargetCount) to review") }
    if plan.unchangedTargetCount > 0 { parts.append("\(plan.unchangedTargetCount) unchanged") }
    if plan.unmatchedCount > 0 { parts.append("\(plan.unmatchedCount) unmatched keys") }
    return parts.isEmpty ? "Nothing to import." : parts.joined(separator: " · ")
  }

  private var importButtonTitle: String {
    let count = plan.applyCount
    return count == 1 ? "Import 1 update" : "Import \(count) updates"
  }

  @ViewBuilder
  private func rowView(row: Binding<AppTranslationImportRow>) -> some View {
    let item = row.wrappedValue
    VStack(alignment: .leading, spacing: 8) {
      Text(item.displayPath)
        .fontWeight(.medium)
      Text("Imported: \(item.importedValue)")
        .font(.caption)
        .foregroundStyle(.secondary)

      if item.isUnmatched {
        Text("No matching key in this workspace — skipped.")
          .font(.caption2)
          .foregroundStyle(.orange)
      } else if item.appTargets.isEmpty {
        Text("This key is excluded from every app — nothing to apply.")
          .font(.caption2)
          .foregroundStyle(.secondary)
      } else {
        ForEach(item.appTargets.indices, id: \.self) { index in
          appTargetRow(
            target: targetBinding(row: row, index: index),
            importedValue: item.importedValue
          )
        }
      }
    }
    .textSelection(.enabled)
  }

  @ViewBuilder
  private func appTargetRow(
    target: Binding<AppTranslationImportTarget>,
    importedValue: String
  ) -> some View {
    let item = target.wrappedValue
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Toggle(isOn: target.isSelected) {
          Text(item.appName)
            .font(.subheadline.weight(.medium))
        }
        .toggleStyle(.checkbox)
        Spacer()
        Text(statusLabel(item.status))
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      if item.isSelected {
        switch item.status {
        case .unchanged:
          Text(item.localValue)
            .font(.caption)
            .foregroundStyle(.tertiary)
        case .newValue:
          Text("No value in this app yet — will use imported text.")
            .font(.caption)
            .foregroundStyle(.secondary)
        case .conflict:
          VStack(alignment: .leading, spacing: 4) {
            Text("In app: \(item.localValue)")
            Text("Imported: \(importedValue)")
          }
          .font(.caption)
          .foregroundStyle(.secondary)
          Picker("Resolution", selection: target.resolution) {
            ForEach(AppTranslationImportResolution.allCases) { option in
              Text(option.label).tag(option)
            }
          }
          .pickerStyle(.segmented)
          .labelsHidden()
        }
      }
    }
    .padding(10)
    .background(
      RoundedRectangle(cornerRadius: 8)
        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
    )
  }

  private func targetBinding(
    row: Binding<AppTranslationImportRow>,
    index: Int
  ) -> Binding<AppTranslationImportTarget> {
    Binding(
      get: { row.wrappedValue.appTargets[index] },
      set: { newValue in
        var updatedRow = row.wrappedValue
        updatedRow.appTargets[index] = newValue
        row.wrappedValue = updatedRow
      }
    )
  }

  private func appScopeBinding(appId: UUID) -> Binding<Bool> {
    Binding(
      get: { plan.isAppEnabled(appId) },
      set: { enabled in
        var updated = plan
        updated.setAppEnabled(appId, enabled: enabled)
        plan = updated
      }
    )
  }

  private func statusLabel(_ status: AppTranslationImportTargetStatus) -> String {
    switch status {
    case .newValue: return "New"
    case .conflict: return "Conflict"
    case .unchanged: return "Unchanged"
    }
  }
}