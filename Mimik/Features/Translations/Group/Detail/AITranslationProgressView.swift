import SwiftUI

/// A destination in the Translations tab's route stack. The navigator retains
/// the observable job owner so Back never destroys the task or its transcript.
struct AITranslationProgressView: View {
  @Environment(TranslationsNavigator.self) private var navigator

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Button { navigator.pop() } label: {
          Label("Back to translations", systemImage: "chevron.left")
        }
        .buttonStyle(.bordered)
        Spacer()
        if let job = navigator.aiTranslationJob, job.bulkAITranslateResult.loading {
          Button(role: .destructive) { job.cancelBulkTranslate() } label: {
            Label("Cancel translation", systemImage: "stop.fill")
          }
          .buttonStyle(.bordered)
        }
      }

      if let job = navigator.aiTranslationJob {
        Text("AI Translation").font(.title.bold())
        summary(job)
        HStack {
          Text("Prompt and response history").font(.headline)
          Spacer()
          Text("\(job.bulkAITranslateHistory.count) requests")
            .foregroundStyle(.secondary)
        }
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 10) {
            if job.bulkAITranslateHistory.isEmpty {
              Text(job.bulkAITranslateResult.loading
                ? "Requests and responses will appear here as they finish."
                : "No requests were recorded.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            ForEach(job.bulkAITranslateHistory) { item in
              VStack(alignment: .leading, spacing: 8) {
                HStack {
                  Text(verbatim: item.key).fontWeight(.semibold)
                  Text("\(item.sourceLanguage) → \(item.targetLanguage)")
                    .foregroundStyle(.secondary)
                  Spacer()
                  Text(verbatim: item.status).font(.caption)
                  Text(String(format: "%.1fs", item.duration))
                    .font(.caption.monospacedDigit())
                }
                Divider()
                Text("Prompt").font(.caption.bold()).foregroundStyle(.secondary)
                Text(verbatim: item.prompt).textSelection(.enabled)
                Text("Response").font(.caption.bold()).foregroundStyle(.secondary)
                Text(verbatim: item.response ?? item.status)
                  .textSelection(.enabled)
                  .foregroundStyle(item.response == nil ? Color.red : Color.primary)
              }
              .font(.callout)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(14)
              .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            }
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        Text("No AI translation job is available.").foregroundStyle(.secondary)
        Spacer()
      }
    }
    .padding(20)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(AppColors.canvasBackground)
  }

  private func summary(_ job: TrslnGroupDetailViewModel) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 24) {
        detail("Provider", job.bulkAIProvider)
        detail("Model", job.bulkAIModel.isEmpty ? "Default model" : job.bulkAIModel)
        Spacer(minLength: 0)
      }
      if job.bulkAITranslateResult.loading {
        if let progress = job.bulkAITranslateProgress, progress.total > 0 {
          ProgressView(value: Double(progress.completed), total: Double(progress.total))
          Text("Processed \(progress.completed) of \(progress.total) keys")
            .font(.callout.monospacedDigit())
        } else {
          HStack {
            ProgressView().controlSize(.small)
            Text("Preparing translations…")
          }
        }
        if let started = job.bulkAITranslateStartedAt {
          TimelineView(.periodic(from: .now, by: 1)) { context in
            Text("Total elapsed: \(Int(max(0, context.date.timeIntervalSince(started))))s")
              .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
          }
        }
      } else if job.bulkAITranslateResult.hasError {
        Label(job.bulkAITranslateResult.error ?? "Translation failed.", systemImage: "exclamationmark.triangle")
          .foregroundStyle(.red).textSelection(.enabled)
      } else if let message = job.bulkAITranslateResult.data {
        Text(verbatim: message).textSelection(.enabled)
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
  }

  private func detail(_ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(label).font(.caption).foregroundStyle(.secondary)
      Text(verbatim: value).font(.callout.weight(.medium)).textSelection(.enabled)
    }
  }
}
