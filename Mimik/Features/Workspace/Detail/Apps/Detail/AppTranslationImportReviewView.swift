//
//  AppTranslationImportReviewView.swift
//  Mimik
//

import SwiftUI

struct AppTranslationImportReviewView: View {
  @Binding var plan: AppTranslationImportPlan
  var targetAppName: String?
  let isApplying: Bool
  let onCancel: () -> Void
  let onImport: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Review import")
        .font(.title2.bold())

      if let targetAppName {
        Text("Target app: \(targetAppName) · \(plan.lang)")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      Text(summaryLine)
        .font(.subheadline)
        .foregroundStyle(.secondary)

      if plan.conflictCount > 0 {
        HStack(spacing: 10) {
          Button("Use imported for all conflicts") {
            applyBulkResolution(.useImported)
          }
          Button("Keep in app for all conflicts") {
            applyBulkResolution(.keepLocal)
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
    .frame(minWidth: 520, idealWidth: 640, minHeight: 360, idealHeight: 520)
  }

  private var summaryLine: String {
    var parts: [String] = []
    if plan.newCount > 0 { parts.append("\(plan.newCount) new") }
    if plan.conflictCount > 0 { parts.append("\(plan.conflictCount) to review") }
    if plan.unchangedCount > 0 { parts.append("\(plan.unchangedCount) unchanged") }
    if plan.unmatchedCount > 0 { parts.append("\(plan.unmatchedCount) unmatched") }
    return parts.isEmpty ? "Nothing to import." : parts.joined(separator: " · ")
  }

  private var importButtonTitle: String {
    let count = plan.applyCount
    return count == 1 ? "Import 1 translation" : "Import \(count) translations"
  }

  private func applyBulkResolution(_ resolution: AppTranslationImportResolution) {
    for index in plan.rows.indices where plan.rows[index].kind == .conflict {
      plan.rows[index].resolution = resolution
    }
  }

  @ViewBuilder
  private func rowView(row: Binding<AppTranslationImportRow>) -> some View {
    let item = row.wrappedValue
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(kindLabel(item.kind))
          .font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
      }
      Text(item.displayPath)
        .fontWeight(.medium)

      switch item.kind {
      case .conflict:
        VStack(alignment: .leading, spacing: 4) {
          Text("In app: \(item.localValue ?? "")")
            .foregroundStyle(.secondary)
          Text("Imported: \(item.importedValue)")
        }
        .font(.caption)
        Picker("Resolution", selection: row.resolution) {
          ForEach(AppTranslationImportResolution.allCases) { option in
            Text(option.label).tag(option)
          }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
      case .newValue:
        Text("Imported: \(item.importedValue)")
          .font(.caption)
          .foregroundStyle(.secondary)
      case .unchanged:
        Text(item.importedValue)
          .font(.caption)
          .foregroundStyle(.tertiary)
      case .unmatched:
        Text("Imported: \(item.importedValue)")
          .font(.caption)
          .foregroundStyle(.orange)
        Text("No matching key in this workspace for this app — skipped.")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
    }
    .textSelection(.enabled)
  }

  private func kindLabel(_ kind: AppTranslationImportRowKind) -> String {
    switch kind {
    case .newValue: return "New"
    case .conflict: return "Conflict"
    case .unchanged: return "Unchanged"
    case .unmatched: return "Unmatched"
    }
  }
}