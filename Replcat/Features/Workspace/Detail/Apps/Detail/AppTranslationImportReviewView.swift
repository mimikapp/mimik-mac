import SwiftUI

struct AppTranslationImportReviewView: View {
  @Bindable var store: AppTranslationImportReviewStore
  let isApplying: Bool
  let onCancel: () -> Void
  let onImport: (AppTranslationImportPlan) -> Void
  private var plan: AppTranslationImportPlan { store.plan }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 8) {
        Text("Review import").font(.title2.bold())
        Text("Language: \(plan.lang)").font(.caption).foregroundStyle(.secondary)
        Text(summaryLine).font(.subheadline).foregroundStyle(.secondary)
      }.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
      if !plan.apps.isEmpty {
        VStack(alignment: .leading, spacing: 8) {
          Text("Target apps").font(.headline)
          ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) {
            ForEach(plan.apps) { app in
              AppTranslationImportAppRow(name: app.name, platformId: app.platformId, isSelected: store.isAppEnabled(app.id)) { store.toggleApp(app.id) }
            }
          }}
          Text("Choose the apps that should receive the imported translations.").font(.caption).foregroundStyle(.secondary)
        }.padding(.horizontal, 20).padding(.top, 12)
      }
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Translations").font(.headline)
          Spacer()
          if plan.conflictTargetCount > 0 {
            Button("Use imported for all") { store.applyBulkConflictResolution(.useImported) }.buttonStyle(.borderless).font(.caption)
            Button("Keep all") { store.applyBulkConflictResolution(.keepLocal) }.buttonStyle(.borderless).font(.caption)
          }
        }.padding(.horizontal, 20).padding(.top, 22)
        ScrollView(.horizontal, showsIndicators: true) {
          ScrollView(.vertical, showsIndicators: true) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
              Section {
                ForEach(plan.rows.indices, id: \.self) { index in
                  tableRow(number: index + 1, row: plan.rows[index])
                }
              } header: {
                tableHeader
              }
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
          }
        }
        .transaction { transaction in transaction.animation = nil }
      }
      HStack { Button("Cancel", action: onCancel); Spacer(); Button { onImport(store.plan) } label: { if isApplying { ProgressView().controlSize(.small) } else { Text(importButtonTitle) } }.keyboardShortcut(.defaultAction).disabled(isApplying || !plan.hasSelectedApps || plan.applyCount == 0) }.padding(20)
    }.frame(minWidth: 700, idealWidth: 900, minHeight: 480, idealHeight: 600)
  }

  private func tableRow(number: Int, row: AppTranslationImportRow) -> some View {
    HStack(alignment: .top, spacing: 0) {
      Text("\(number)").frame(width: 44, alignment: .leading)
      VStack(alignment: .leading, spacing: 4) { Text(verbatim: row.displayPath).font(.subheadline.weight(.medium)).lineLimit(1); if let originalKey = row.originalKey { Text("XML: \(originalKey)").font(.caption2).foregroundStyle(.secondary).lineLimit(1) }; Text(verbatim: row.importedValue).font(.caption).foregroundStyle(.secondary).lineLimit(1) }.frame(width: 260, alignment: .leading)
      ForEach(visibleApps) { app in targetCell(row: row, appId: app.id).frame(width: 190, alignment: .leading) }
    }.frame(minHeight: 64).padding(.vertical, 4).overlay(alignment: .bottom) { Divider() }
  }

  private var tableHeader: some View {
    HStack(spacing: 0) {
      Text("#").frame(width: 44, alignment: .leading)
      Text("Key").frame(width: 260, alignment: .leading)
      ForEach(visibleApps) { Text($0.name).frame(width: 190, alignment: .leading) }
    }
    .font(.caption.weight(.semibold))
    .foregroundStyle(.secondary)
    .padding(.vertical, 8)
    .padding(.horizontal, 8)
    .background(.bar)
  }

  @ViewBuilder private func targetCell(row: AppTranslationImportRow, appId: UUID) -> some View {
    if let target = row.appTargets.first(where: { $0.appId == appId }) {
      VStack(alignment: .leading, spacing: 4) {
        Toggle(isOn: store.bindingForTarget(rowId: row.id, appId: appId)) {
          Text(target.status == .newValue ? "Insert" : "Override")
            .font(.caption)
        }.toggleStyle(.checkbox)
        if target.status == .conflict && target.isSelected {
          Picker("", selection: store.bindingForTargetResolution(rowId: row.id, appId: appId)) { ForEach(AppTranslationImportResolution.allCases) { Text($0.label).tag($0) } }.pickerStyle(.menu).labelsHidden().controlSize(.small)
          Text("Current: \(target.localValue)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
      }
    } else { Text("Not in app").font(.caption2).foregroundStyle(.tertiary) }
  }

  private var summaryLine: String {
    var parts: [String] = []; if plan.newTargetCount > 0 { parts.append("\(plan.newTargetCount) new") }; if plan.conflictTargetCount > 0 { parts.append("\(plan.conflictTargetCount) to review") }; if plan.unchangedTargetCount > 0 { parts.append("\(plan.unchangedTargetCount) unchanged") }; if plan.unmatchedCount > 0 { parts.append("\(plan.unmatchedCount) new keys") }; return parts.isEmpty ? "Nothing to import." : parts.joined(separator: " · ")
  }
  private var visibleApps: [AppTranslationImportAppOption] {
    plan.apps.filter { store.isAppEnabled($0.id) }
  }
  private var importButtonTitle: String { let count = plan.applyCount; return count == 1 ? "Import 1 update" : "Import \(count) updates" }
}

private struct AppTranslationImportAppRow: View {
  let name: String; let platformId: String; let isSelected: Bool; let action: () -> Void
  var body: some View { Button(action: action) { HStack(spacing: 8) { Image(SupportedPlatforms.getImage(for: platformId)).resizable().scaledToFit().frame(width: 16, height: 16).saturation(isSelected ? 1 : 0).opacity(isSelected ? 1 : 0.4); Text(name).font(.subheadline.weight(.medium)).lineLimit(1); Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").foregroundStyle(isSelected ? AppColors.primaryStart : .secondary) }.padding(.horizontal, 12).padding(.vertical, 9).background(RoundedRectangle(cornerRadius: 10).fill(isSelected ? AppColors.primaryStart.opacity(0.1) : Color(nsColor: .controlBackgroundColor))).overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? AppColors.primaryStart : Color(nsColor: .separatorColor))) }.buttonStyle(.plain).accessibilityLabel(name) }
}
