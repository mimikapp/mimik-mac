//
//  TranslationAISettingsView.swift
//  Replcat
//

import SwiftUI
import FactoryKit

struct TranslationAISettingsView: View {
  @State private var viewModel = TranslationAISettingsViewModel(
    aiUsecase: Container.shared.aiTranslationUsecase.resolve()
  )

  var body: some View {
    Form {
      Section {
        Toggle("Enable Translation AI", isOn: $viewModel.isEnabled)
          .onChange(of: viewModel.isEnabled) { _, enabled in
            if !enabled { viewModel.resetActionFeedback() }
            viewModel.persist()
          }

        Picker("Provider", selection: $viewModel.provider) {
          ForEach(ReplcatTranslationAIPreferences.Provider.allCases) { provider in
            Text(provider.settingsPickerLabel).tag(provider)
          }
        }
        .onChange(of: viewModel.provider) { _, _ in
          viewModel.providerDidChange()
        }
      } header: {
        Text("Translation AI")
      } footer: {
        Text(
          "App-wide setting. Uses your workspace default language as the source. Model temperature is fixed at 0. API keys live in the Keychain (this device only) and are read at request time—not kept in memory after you close this screen."
        )
      }

      if viewModel.isEnabled {
        Section {
          Text(viewModel.provider.privacyNotice)
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
        } header: {
          Text("Privacy")
        } footer: {
          if viewModel.provider.isExperimental {
            Text(
              "Experimental: requires your own API key and provider billing (credits). Local Ollama and LM Studio are the supported path for everyday use."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
          }
        }

        switch viewModel.provider {
        case .ollama:
          ollamaSection
        case .lmStudio:
          lmStudioSection
        case .openAI:
          cloudAPISection(
            title: "ChatGPT",
            apiKey: $viewModel.openAIAPIKey,
            hasStoredKey: viewModel.hasOpenAIAPIKey,
            model: $viewModel.openAIModel,
            apiKeyFooter:
              "ChatGPT Plus does not pay for this. Create an API key and set up billing on [platform.openai.com](https://platform.openai.com/api-keys) (prepaid API credits, pay-as-you-go).",
            removeStoredKey: {
              viewModel.clearStoredAPIKey(
                account: "openai.apiKey",
                field: \.openAIAPIKey,
                hasFlag: \.hasOpenAIAPIKey
              )
            }
          )
        case .anthropic:
          cloudAPISection(
            title: "Claude",
            apiKey: $viewModel.anthropicAPIKey,
            hasStoredKey: viewModel.hasAnthropicAPIKey,
            model: $viewModel.anthropicModel,
            apiKeyFooter:
              "Create an API key in the [Anthropic console](https://console.anthropic.com/settings/keys).",
            removeStoredKey: {
              viewModel.clearStoredAPIKey(
                account: "anthropic.apiKey",
                field: \.anthropicAPIKey,
                hasFlag: \.hasAnthropicAPIKey
              )
            }
          )
        case .cursor:
          cursorSection
        case .gemini:
          cloudAPISection(
            title: "Gemini",
            apiKey: $viewModel.geminiAPIKey,
            hasStoredKey: viewModel.hasGeminiAPIKey,
            model: $viewModel.geminiModel,
            apiKeyFooter:
              "Create an API key in [Google AI Studio](https://aistudio.google.com/apikey).",
            removeStoredKey: {
              viewModel.clearStoredAPIKey(
                account: "gemini.apiKey",
                field: \.geminiAPIKey,
                hasFlag: \.hasGeminiAPIKey
              )
            }
          )
        }

        actionSection

        if let status = viewModel.statusMessage {
          Section {
            Text(status)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      }
    }
    .formStyle(.grouped)
    .frame(minWidth: 480, minHeight: 460)
    .padding()
    .navigationTitle("Translation AI")
    .onAppear {
      viewModel.loadFromPreferences()
    }
    .onDisappear {
      viewModel.persist()
      viewModel.clearSensitiveFieldsFromMemory()
    }
  }

  @ViewBuilder
  private var ollamaSection: some View {
    Section("Ollama") {
      TextField("Base URL", text: $viewModel.ollamaBaseURL)
        .textFieldStyle(.roundedBorder)
        .onSubmit { viewModel.persist() }
      modelRow(model: $viewModel.ollamaModel, manualPlaceholder: "Model name")
    }
  }

  @ViewBuilder
  private var lmStudioSection: some View {
    Section("LM Studio") {
      TextField("API base URL", text: $viewModel.lmStudioBaseURL)
        .textFieldStyle(.roundedBorder)
        .onSubmit { viewModel.persist() }
      Text("OpenAI-compatible local endpoint. Default: http://127.0.0.1:1234/v1")
        .font(.caption)
        .foregroundStyle(.secondary)
      modelRow(model: $viewModel.lmStudioModel, manualPlaceholder: "Model identifier")
    }
  }

  @ViewBuilder
  private var cursorSection: some View {
    Section {
      apiKeyField(
        text: $viewModel.cursorAPIKey,
        hasStoredKey: viewModel.hasCursorAPIKey,
        removeStoredKey: {
          viewModel.clearStoredAPIKey(
            account: "cursor.apiKey",
            field: \.cursorAPIKey,
            hasFlag: \.hasCursorAPIKey
          )
        }
      )
      TextField("API base URL", text: $viewModel.cursorBaseURL)
        .textFieldStyle(.roundedBorder)
        .onSubmit { viewModel.persist() }
      Text(
        "HTTPS OpenAI-compatible endpoint. Approved by default: api.openai.com and api2.cursor.sh."
      )
      .font(.caption)
      .foregroundStyle(.secondary)

      if viewModel.cursorHostRequiresCustomOptIn {
        Toggle(
          "Allow custom API host",
          isOn: $viewModel.cursorAllowsCustomAPIHost
        )
        .onChange(of: viewModel.cursorAllowsCustomAPIHost) { _, _ in
          viewModel.persist()
        }
        Text(
          "The current host is not on Replcat's approved list. Enable this only if you trust that server with your strings and API key."
        )
        .font(.caption)
        .foregroundStyle(.orange)
      }

      modelRow(model: $viewModel.cursorModel, manualPlaceholder: "Model ID")
    } header: {
      providerSectionHeader("Cursor", experimental: true)
    }
  }

  @ViewBuilder
  private func cloudAPISection(
    title: String,
    apiKey: Binding<String>,
    hasStoredKey: Bool,
    model: Binding<String>,
    apiKeyFooter: String,
    removeStoredKey: @escaping () -> Void
  ) -> some View {
    Section {
      apiKeyField(text: apiKey, hasStoredKey: hasStoredKey, removeStoredKey: removeStoredKey)
      settingsCaptionMarkdown(apiKeyFooter)
      modelRow(model: model, manualPlaceholder: "Model ID")
    } header: {
      providerSectionHeader(title, experimental: true)
    }
  }

  @ViewBuilder
  private func providerSectionHeader(_ title: String, experimental: Bool) -> some View {
    HStack(spacing: 8) {
      Text(title)
      if experimental {
        Text("Experimental")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.orange)
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
          .background(Capsule().fill(Color.orange.opacity(0.14)))
      }
    }
  }

  @ViewBuilder
  private func settingsCaptionMarkdown(_ source: String) -> some View {
    if let attributed = try? AttributedString(
      markdown: source,
      options: AttributedString.MarkdownParsingOptions(
        interpretedSyntax: .inlineOnlyPreservingWhitespace
      )
    ) {
      Text(attributed)
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    } else {
      Text(source)
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  @ViewBuilder
  private func apiKeyField(
    text: Binding<String>,
    hasStoredKey: Bool,
    removeStoredKey: (() -> Void)? = nil
  ) -> some View {
    SecureField(hasStoredKey ? "New API key (optional)" : "API key", text: text)
      .textFieldStyle(.roundedBorder)
      .onSubmit { viewModel.persist() }
    if hasStoredKey, text.wrappedValue.isEmpty {
      Text("A key is stored in Keychain. Type here only to replace it.")
        .font(.caption2)
        .foregroundStyle(.secondary)
      if let removeStoredKey {
        Button("Remove stored API key…", role: .destructive, action: removeStoredKey)
          .font(.caption)
      }
    }
  }

  @ViewBuilder
  private func modelRow(model: Binding<String>, manualPlaceholder: String) -> some View {
    HStack {
      if viewModel.availableModels.isEmpty {
        TextField(manualPlaceholder, text: model)
          .textFieldStyle(.roundedBorder)
          .onSubmit { viewModel.persist() }
      } else {
        Picker("Model", selection: model) {
          ForEach(viewModel.availableModels, id: \.self) { name in
            Text(name).tag(name)
          }
        }
        .onChange(of: model.wrappedValue) { _, _ in viewModel.persist() }
      }

      Button("Load models") {
        viewModel.runAfterFieldEditingCommits {
          viewModel.refreshModels()
        }
      }
      .disabled(viewModel.modelsState.loading)
    }
  }

  @ViewBuilder
  private var actionSection: some View {
    Section {
      if viewModel.modelsState.loading || viewModel.testState.loading {
        ProgressView()
      }
      if let error = viewModel.modelsState.error ?? viewModel.testState.error {
        Text(error)
          .font(.callout)
          .foregroundStyle(.red)
          .fixedSize(horizontal: false, vertical: true)
      }
      Button("Test connection") {
        viewModel.runAfterFieldEditingCommits {
          viewModel.testConnection()
        }
      }
      .disabled(viewModel.testState.loading)
    }
  }
}

#Preview {
  TranslationAISettingsView()
}
