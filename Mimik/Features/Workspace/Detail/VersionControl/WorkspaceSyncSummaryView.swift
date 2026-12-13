import SwiftUI

struct WorkspaceSyncSummaryView: View {
  let summary: WorkspaceSyncSummary
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Sync summary").font(.title2.bold())
      Text("\(summary.date.formatted()) · \(summary.revision.prefix(8))")
        .font(.caption).foregroundStyle(.secondary)
      Text(summary.headline).font(.headline)
      if !summary.incoming.isEmpty {
        let totals = Dictionary(grouping: summary.incoming, by: \.action)
        Text([SyncChange.Action.added, .updated, .deleted].compactMap { action in
          totals[action].map { "\($0.count) \(action.rawValue)" }
        }.joined(separator: " · ")).foregroundStyle(.secondary)
      }
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 12) {
          changes(summary.incoming)
          if !summary.kept.isEmpty {
            Text("Local changes kept · \(summary.kept.count)").font(.headline)
            changes(summary.kept)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction) }
    }
    .padding(24)
    .frame(minWidth: 460, idealWidth: 560, minHeight: 300, idealHeight: 460)
  }

  private func changes(_ rows: [SyncChange]) -> some View {
    ForEach(Array(rows.enumerated()), id: \.offset) { _, change in
      VStack(alignment: .leading, spacing: 4) {
        Text("\(change.kind) \(change.action.rawValue)").font(.caption).foregroundStyle(.secondary)
        Text(change.title).fontWeight(.medium)
        if let before = change.before { Text("Before: \(before)") }
        if let after = change.after { Text("After: \(after)") }
      }
      .textSelection(.enabled)
      Divider()
    }
  }
}
