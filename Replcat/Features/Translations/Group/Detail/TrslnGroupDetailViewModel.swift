//
//  TrslnGroupDetailViewModel.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 04/05/26.
//

import Foundation

@Observable
class TrslnGroupDetailViewModel {
  private let detailUsecase: TranslationGroupDetailUsecase
  private let getWorkspaceUsecase: GetWorkspaceUsecase
  private let langUsecase: AddLanguageUsecase
  private let valueUsecase: TranslationValueUsecase
  private let listAppsUsecase: ListWorkspaceAppsUsecase
  private let aiTranslationUsecase: AITranslationUsecase

  init(
    detailUsecase: TranslationGroupDetailUsecase,
    getWorkspaceUsecase: GetWorkspaceUsecase,
    langUsecase: AddLanguageUsecase,
    valueUsecase: TranslationValueUsecase,
    listAppsUsecase: ListWorkspaceAppsUsecase,
    aiTranslationUsecase: AITranslationUsecase,
  ) {
    self.detailUsecase = detailUsecase
    self.getWorkspaceUsecase = getWorkspaceUsecase
    self.langUsecase = langUsecase
    self.valueUsecase = valueUsecase
    self.listAppsUsecase = listAppsUsecase
    self.aiTranslationUsecase = aiTranslationUsecase
  }

  var childGroups: ViewState<[TranslationGroupDTO]> = .loading()
  var keys: ViewState<[KeyListItem]> = .loading()
  var workspaceApps: ViewState<[WSAppDTO]> = .loading()
  var activeLanguages: [WSLangDTO] = []
  var defaultLang: String = ""
  var bulkAITranslateResult: ViewState<String> = .idle()
  var bulkAITranslateProgress: (completed: Int, total: Int)?
  var bulkAITranslateStartedAt: Date?
  var bulkAITranslateHistory: [AITranslationPromptRecord] = []
  private var bulkAITranslateTask: Task<Void, Never>?
  private var bulkAIJobID = UUID()
  var bulkAIProvider = ""
  var bulkAIModel = ""

  /// Loads the direct subgroups and keys that live inside `groupId`, plus
  /// enough language/value data to show each key's default-language
  /// translation and how many active languages still need one.
  func load(groupId: UUID, workspaceId: UUID, searchQuery: String = "") {
    if searchQuery.isEmpty { keys = .loading() }
    if searchQuery.isEmpty {
      childGroups = .loading()
      workspaceApps = .loading()
    }
    Task {
      do {
        async let childrenTask = detailUsecase.getChildren(id: groupId)
        async let workspaceTask = getWorkspaceUsecase.get(id: workspaceId)
        async let addedLangsTask = langUsecase.getAddedLanguages(workspaceId: workspaceId)
        async let appsTask = listAppsUsecase.list(workspaceId: workspaceId)

        let (children, workspace, addedLangs, apps) = try await (
          childrenTask, workspaceTask, addedLangsTask, appsTask
        )
        let rawKeys = searchQuery.isEmpty
          ? try await detailUsecase.getKeys(groupId: groupId)
          : try await detailUsecase.getWorkspaceKeys(workspaceId: workspaceId)

        let activeLangs = addedLangs.values
          .filter { $0.active }
          .sorted { lhs, rhs in
            if lhs.code == workspace.defLang { return true }
            if rhs.code == workspace.defLang { return false }
            return lhs.name < rhs.name
          }
        let activeLangCodes = activeLangs.map(\.code)

        let groups: [TranslationGroupDTO]
        if searchQuery.isEmpty {
          groups = []
        } else {
          groups = try await detailUsecase.getAllGroups(workspaceId: workspaceId)
        }
        let groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
        let values = try await valueUsecase.getValues(forKeyIds: rawKeys.map { $0.id })
        let valuesByKeyId = Dictionary(grouping: values, by: { $0.keyId })

        let items = rawKeys.map { key -> KeyListItem in
          // Default-only (appId == nil) - this list always shows the
          // shared value, never a per-app override, so it can't mix the
          // two together when both exist for the same key+lang.
          let keyValues = (valuesByKeyId[key.id] ?? []).filter { $0.appId == nil }
          let valuesByLang = Dictionary(
            keyValues.map { ($0.lang, $0.value) },
            uniquingKeysWith: { _, latest in latest }
          )
          let translatedCount = activeLangCodes.filter {
            !(valuesByLang[$0] ?? "").isEmpty
          }.count

          return KeyListItem(
            key: key,
            defaultLangValue: valuesByLang[workspace.defLang],
            translatedCount: translatedCount,
            totalLanguages: activeLangCodes.count,
            groupPath: searchQuery.isEmpty ? nil : groupPath(for: key, groupsById: groupsById)
          )
        }

        await MainActor.run {
          childGroups = .success(data: children)
          keys = .success(data: items)
          workspaceApps = .success(data: apps)
          activeLanguages = activeLangs
          defaultLang = workspace.defLang
        }
      } catch {
        if Task.isCancelled { return }
        await MainActor.run {
          childGroups = .failure(error: "Failed to load subgroups for this group")
          keys = .failure(error: "Failed to load keys for this group")
          workspaceApps = .failure(error: "Failed to load this workspace's apps")
        }
      }
    }
  }

  private func groupPath(for key: TranslationKeyDTO, groupsById: [UUID: TranslationGroupDTO]) -> String? {
    var parts: [String] = []; var id: UUID? = key.groupId
    while let groupId = id, let group = groupsById[groupId] { if group.parentGroupId != nil { parts.insert(group.key, at: 0) }; id = group.parentGroupId }
    return parts.isEmpty ? nil : parts.joined(separator: " › ")
  }

  func bulkTranslateWithAI(
    workspaceId: UUID,
    groupId: UUID,
    mode: AITranslationFillMode
  ) {
    bulkAITranslateResult = .loading()
    let jobID = UUID()
    bulkAIJobID = jobID
    bulkAIProvider = ReplcatTranslationAIPreferences.provider.displayName
    switch ReplcatTranslationAIPreferences.provider {
    case .ollama: bulkAIModel = ReplcatTranslationAIPreferences.ollamaModel
    case .lmStudio: bulkAIModel = ReplcatTranslationAIPreferences.lmStudioModel
    case .openAI: bulkAIModel = ReplcatTranslationAIPreferences.openAIModel
    case .anthropic: bulkAIModel = ReplcatTranslationAIPreferences.anthropicModel
    case .cursor: bulkAIModel = ReplcatTranslationAIPreferences.cursorModel
    case .gemini: bulkAIModel = ReplcatTranslationAIPreferences.geminiModel
    }
    bulkAITranslateProgress = (0, 0)
    bulkAITranslateStartedAt = Date()
    bulkAITranslateHistory = []
    bulkAITranslateTask?.cancel()
    bulkAITranslateTask = Task { [weak self] in
      guard let strongSelf = self else { return }
      do {
        let result = try await strongSelf.aiTranslationUsecase.translateAndSaveGroup(
          workspaceId: workspaceId,
          groupId: groupId,
          mode: mode
          , progress: { [weak self] completed, total in
            Task { @MainActor in
              guard let self, self.bulkAIJobID == jobID, self.bulkAITranslateResult.loading else { return }
              self.bulkAITranslateProgress = (completed, total)
            }
          }
          , event: { [weak self] record in
            Task { @MainActor in
              guard let self, self.bulkAIJobID == jobID else { return }
              self.bulkAITranslateHistory.append(record)
            }
          }
        )
        await MainActor.run {
          guard strongSelf.bulkAIJobID == jobID, !Task.isCancelled else { return }
          strongSelf.bulkAITranslateResult = .success(
            data: "Translated \(result.translatedCount) string(s). Skipped \(result.skippedCount). Provider: \(result.provider) · Model: \(result.model) · Duration: \(Self.formatDuration(result.duration))"
          )
          strongSelf.bulkAITranslateProgress = nil
          strongSelf.bulkAITranslateStartedAt = nil
        }
        strongSelf.load(groupId: groupId, workspaceId: workspaceId)
      } catch {
        if Task.isCancelled { return }
        await MainActor.run {
          guard strongSelf.bulkAIJobID == jobID else { return }
          strongSelf.bulkAITranslateResult = .failure(
            error: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
          )
          strongSelf.bulkAITranslateProgress = nil
          strongSelf.bulkAITranslateStartedAt = nil
        }
      }
    }
  }

  func deleteKey(_ key: TranslationKeyDTO, workspaceId: UUID, groupId: UUID) {
    Task {
      do {
        try await detailUsecase.deleteKey(id: key.id)
        self.load(groupId: groupId, workspaceId: workspaceId)
      } catch {
        // The list remains intact; the next reload will surface any server error.
      }
    }
  }

  func cancelBulkTranslate() {
    bulkAIJobID = UUID()
    bulkAITranslateTask?.cancel()
    bulkAITranslateTask = nil
    bulkAITranslateProgress = nil
    bulkAITranslateStartedAt = nil
    bulkAITranslateResult = .success(data: "Translation cancelled. Previously saved translations are kept.")
  }

  private static func formatDuration(_ value: TimeInterval) -> String {
    value < 60 ? String(format: "%.1fs", value) : String(format: "%.1fm", value / 60)
  }
}
