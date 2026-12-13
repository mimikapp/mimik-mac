//
//  AITranslationUsecase.swift
//  Mimik
//

import Foundation

enum AITranslationFillMode: Sendable {
  /// Skip langs that already have non-empty shared default text.
  case missingOnly
  /// Re-translate every active non-default language.
  case allTargets
}

struct AITranslationBatchResult: Sendable {
  let translatedCount: Int
  let skippedCount: Int
  let provider: String
  let model: String
  let duration: TimeInterval
}

struct AITranslationPromptRecord: Identifiable, Sendable {
  let id = UUID()
  let key: String
  let sourceLanguage: String
  let targetLanguage: String
  let prompt: String
  let response: String?
  let duration: TimeInterval
  let status: String
}

final class AITranslationUsecase {
  private let client: TranslationAIClient
  private let repo: WSTranslationRepo
  private let getWorkspaceUsecase: GetWorkspaceUsecase
  private let langUsecase: AddLanguageUsecase
  private let valueUsecase: TranslationValueUsecase

  init(
    client: TranslationAIClient,
    repo: WSTranslationRepo,
    getWorkspaceUsecase: GetWorkspaceUsecase,
    langUsecase: AddLanguageUsecase,
    valueUsecase: TranslationValueUsecase
  ) {
    self.client = client
    self.repo = repo
    self.getWorkspaceUsecase = getWorkspaceUsecase
    self.langUsecase = langUsecase
    self.valueUsecase = valueUsecase
  }

  func listAvailableModels() async throws -> [String] {
    try ensureCanListModels()
    return try await client.listModels()
  }

  func testTranslateSample() async throws -> String {
    try ensureConfigured()
    return try await client.translate(
      TranslationAIRequest(
        sourceText: "Hello",
        sourceLanguageName: "English",
        sourceLanguageCode: "en",
        targetLanguageName: "Spanish",
        targetLanguageCode: "es",
        keyName: "greeting"
      )
    )
  }

  /// Fills in-memory strings for one key; does not persist.
  func proposeForKey(
    workspaceId: UUID,
    keyName: String,
    defaultLangCode: String,
    sourceText: String,
    existingValuesByLang: [String: String],
    mode: AITranslationFillMode
  ) async throws -> [String: String] {
    try ensureConfigured()
    let context = try await workspaceLanguageContext(workspaceId: workspaceId)
    guard defaultLangCode == context.defaultLangCode else { return [:] }

    let sourceName = context.name(for: defaultLangCode)
    var result: [String: String] = [:]

    for lang in context.activeLangs where lang.code != context.defaultLangCode {
      let existing = existingValuesByLang[lang.code] ?? ""
      if mode == .missingOnly, !existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        continue
      }
      let translated = try await client.translate(
        TranslationAIRequest(
          sourceText: sourceText,
          sourceLanguageName: sourceName,
          sourceLanguageCode: defaultLangCode,
          targetLanguageName: lang.name,
          targetLanguageCode: lang.code,
          keyName: keyName
        )
      )
      result[lang.code] = translated
    }
    return result
  }

  /// Persists shared default translations (not per-app overrides) for one key.
  func translateAndSaveKey(
    workspaceId: UUID,
    key: TranslationKeyDTO,
    mode: AITranslationFillMode
  ) async throws -> AITranslationBatchResult {
    try ensureConfigured()
    let context = try await workspaceLanguageContext(workspaceId: workspaceId)
    let values = try await valueUsecase.getValues(forKeyId: key.id)
    let shared = Dictionary(
      values.filter { $0.appId == nil }.map { ($0.lang, $0.value) },
      uniquingKeysWith: { _, latest in latest }
    )
    guard let source = shared[context.defaultLangCode]?
      .trimmingCharacters(in: .whitespacesAndNewlines),
      !source.isEmpty
    else { throw TranslationAIError.emptySourceText }

    let provenance = currentProvenanceJSON()
    var translated = 0
    var skipped = 0

    for lang in context.activeLangs where lang.code != context.defaultLangCode {
      let existing = shared[lang.code] ?? ""
      if mode == .missingOnly, !existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        skipped += 1
        continue
      }
      let text = try await client.translate(
        TranslationAIRequest(
          sourceText: source,
          sourceLanguageName: context.name(for: context.defaultLangCode),
          sourceLanguageCode: context.defaultLangCode,
          targetLanguageName: lang.name,
          targetLanguageCode: lang.code,
          keyName: key.key
        )
      )
      _ = try await valueUsecase.save(
        keyId: key.id,
        lang: lang.code,
        value: text,
        translatedBy: provenance
      )
      translated += 1
    }
    return AITranslationBatchResult(translatedCount: translated, skippedCount: skipped, provider: MimikTranslationAIPreferences.provider.displayName, model: modelName(), duration: 0)
  }

  /// All keys in `groupId` and nested subgroups.
  func translateAndSaveGroup(
    workspaceId: UUID,
    groupId: UUID,
    mode: AITranslationFillMode,
    progress: ((Int, Int) -> Void)? = nil,
    event: ((AITranslationPromptRecord) -> Void)? = nil
  ) async throws -> AITranslationBatchResult {
    try ensureConfigured()
    let keys = try await keysInGroupSubtree(workspaceId: workspaceId, groupId: groupId)
    let startedAt = Date()
    var translated = 0
    var skipped = 0
    for (index, key) in keys.enumerated() {
      try Task.checkCancellation()
      let result = try await translateAndSaveKeyWithEvents(workspaceId: workspaceId, key: key, mode: mode, event: event)
      translated += result.translatedCount
      skipped += result.skippedCount
      progress?(index + 1, keys.count)
    }
    return AITranslationBatchResult(translatedCount: translated, skippedCount: skipped, provider: MimikTranslationAIPreferences.provider.displayName, model: modelName(), duration: Date().timeIntervalSince(startedAt))
  }

  private func translateAndSaveKeyWithEvents(workspaceId: UUID, key: TranslationKeyDTO, mode: AITranslationFillMode, event: ((AITranslationPromptRecord) -> Void)? = nil) async throws -> AITranslationBatchResult {
    try ensureConfigured()
    let context = try await workspaceLanguageContext(workspaceId: workspaceId)
    let values = try await valueUsecase.getValues(forKeyId: key.id)
    let shared = Dictionary(values.filter { $0.appId == nil }.map { ($0.lang, $0.value) }, uniquingKeysWith: { _, latest in latest })
    guard let source = shared[context.defaultLangCode], !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw TranslationAIError.emptySourceText }
    var translated = 0; var skipped = 0
    for lang in context.activeLangs where lang.code != context.defaultLangCode {
      if mode == .missingOnly, !(shared[lang.code] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        skipped += 1
        continue
      }
      let prompt = "Translate \(key.key) from \(context.defaultLangCode) to \(lang.code): \(source)"
      let started = Date()
      do {
        let response = try await client.translate(TranslationAIRequest(sourceText: source, sourceLanguageName: context.name(for: context.defaultLangCode), sourceLanguageCode: context.defaultLangCode, targetLanguageName: context.name(for: lang.code), targetLanguageCode: lang.code, keyName: key.key))
        _ = try await valueUsecase.save(keyId: key.id, lang: lang.code, value: response, translatedBy: currentProvenanceJSON())
        translated += 1
        event?(AITranslationPromptRecord(key: key.key, sourceLanguage: context.defaultLangCode, targetLanguage: lang.code, prompt: prompt, response: response, duration: Date().timeIntervalSince(started), status: "Completed"))
      } catch {
        event?(AITranslationPromptRecord(key: key.key, sourceLanguage: context.defaultLangCode, targetLanguage: lang.code, prompt: prompt, response: nil, duration: Date().timeIntervalSince(started), status: error.localizedDescription))
        throw error
      }
    }
    return AITranslationBatchResult(translatedCount: translated, skippedCount: skipped, provider: MimikTranslationAIPreferences.provider.displayName, model: modelName(), duration: 0)
  }

  private func modelName() -> String {
    switch MimikTranslationAIPreferences.provider {
    case .ollama: return MimikTranslationAIPreferences.ollamaModel
    case .openAI: return MimikTranslationAIPreferences.openAIModel
    case .anthropic: return MimikTranslationAIPreferences.anthropicModel
    case .cursor: return MimikTranslationAIPreferences.cursorModel
    case .gemini: return MimikTranslationAIPreferences.geminiModel
    }
  }


  // MARK: - Internals

  private struct WorkspaceLanguageContext {
    let defaultLangCode: String
    let activeLangs: [WSLangDTO]

    func name(for code: String) -> String {
      activeLangs.first(where: { $0.code == code })?.name ?? code
    }
  }

  private func ensureCanListModels() throws {
    guard MimikTranslationAIPreferences.isEnabled else {
      throw TranslationAIError.notConfigured
    }
    guard MimikTranslationAIPreferences.canListModels else {
      throw TranslationAIError.notConfigured
    }
  }

  private func ensureConfigured() throws {
    guard MimikTranslationAIPreferences.isConfigured else {
      throw TranslationAIError.notConfigured
    }
  }

  private func currentProvenanceJSON() -> String {
    switch MimikTranslationAIPreferences.provider {
      case .ollama:
        return TranslationProvenance.ollama(model: MimikTranslationAIPreferences.ollamaModel).jsonString()
      case .openAI:
        return TranslationProvenance.openAI(model: MimikTranslationAIPreferences.openAIModel).jsonString()
      case .anthropic:
        return TranslationProvenance.anthropic(model: MimikTranslationAIPreferences.anthropicModel).jsonString()
      case .cursor:
        return TranslationProvenance.cursor(model: MimikTranslationAIPreferences.cursorModel).jsonString()
      case .gemini:
        return TranslationProvenance.gemini(model: MimikTranslationAIPreferences.geminiModel).jsonString()
    }
  }

  private func workspaceLanguageContext(workspaceId: UUID) async throws -> WorkspaceLanguageContext {
    async let workspaceTask = getWorkspaceUsecase.get(id: workspaceId)
    async let langsTask = langUsecase.getAddedLanguages(workspaceId: workspaceId)
    let (workspace, added) = try await (workspaceTask, langsTask)
    let active = added.values
      .filter { $0.active }
      .sorted { $0.name < $1.name }
    return WorkspaceLanguageContext(defaultLangCode: workspace.defLang, activeLangs: active)
  }

  private func keysInGroupSubtree(workspaceId: UUID, groupId: UUID) async throws -> [TranslationKeyDTO] {
    let groups = try await repo.fetchAllGroups(workspaceId: workspaceId)
    if groups.first(where: { $0.id == groupId })?.key == DEFAULT_KEY_ROOT_TRANSLATION_GROUP {
      return try await repo.fetchKeysByWorkspaceId(workspaceId: workspaceId)
    }
    let subtreeGroupIds = descendantGroupIds(rootId: groupId, groups: groups)
    let allKeys = try await repo.fetchKeysByWorkspaceId(workspaceId: workspaceId)
    return allKeys.filter { key in
      guard let groupId = key.groupId else { return false }
      return subtreeGroupIds.contains(groupId)
    }
  }

  private func descendantGroupIds(rootId: UUID, groups: [TranslationGroupDTO]) -> Set<UUID> {
    var ids: Set<UUID> = [rootId]
    var frontier = [rootId]
    while let parentId = frontier.popLast() {
      let children = groups.filter { $0.parentGroupId == parentId }
      for child in children where !ids.contains(child.id) {
        ids.insert(child.id)
        frontier.append(child.id)
      }
    }
    return ids
  }
}
