//
//  TranslationAISettingsView.swift
//  Mimik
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
          .onChange(of: viewModel.isEnabled) { _, _ in viewModel.persist() }

        Picker("Provider", selection: $viewModel.provider) {
          ForEach(MimikTranslationAIPreferences.Provider.allCases) { provider in
            Text(provider.displayName).tag(provider)
          }
        }
        .onChange(of: viewModel.provider) { _, _ in
          viewModel.availableModels = []
          viewModel.persist()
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
            apiKeyFooter: "Create an API key at platform.openai.com."
          )
        case .anthropic:
          cloudAPISection(
            title: "Claude",
            apiKey: $viewModel.anthropicAPIKey,
            hasStoredKey: viewModel.hasAnthropicAPIKey,
            model: $viewModel.anthropicModel,
            apiKeyFooter: "Create an API key in the Anthropic console."
          )
        case .cursor:
          cursorSection
        case .gemini:
          cloudAPISection(
            title: "Gemini",
            apiKey: $viewModel.geminiAPIKey,
            hasStoredKey: viewModel.hasGeminiAPIKey,
            model: $viewModel.geminiModel,
            apiKeyFooter: "Create an API key in Google AI Studio (aistudio.google.com)."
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
    Section("Cursor") {
      apiKeyField(
        text: $viewModel.cursorAPIKey,
        hasStoredKey: viewModel.hasCursorAPIKey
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
          "The current host is not on Mimik's approved list. Enable this only if you trust that server with your strings and API key."
        )
        .font(.caption)
        .foregroundStyle(.orange)
      }

      modelRow(model: $viewModel.cursorModel, manualPlaceholder: "Model ID")
    }
  }

  @ViewBuilder
  private func cloudAPISection(
    title: String,
    apiKey: Binding<String>,
    hasStoredKey: Bool,
    model: Binding<String>,
    apiKeyFooter: String
  ) -> some View {
    Section(title) {
      apiKeyField(text: apiKey, hasStoredKey: hasStoredKey)
      Text(apiKeyFooter)
        .font(.caption)
        .foregroundStyle(.secondary)
      modelRow(model: model, manualPlaceholder: "Model ID")
    }
  }

  @ViewBuilder
  private func apiKeyField(text: Binding<String>, hasStoredKey: Bool) -> some View {
    SecureField(hasStoredKey ? "New API key (optional)" : "API key", text: text)
      .textFieldStyle(.roundedBorder)
      .onSubmit { viewModel.persist() }
    if hasStoredKey, text.wrappedValue.isEmpty {
      Text("A key is stored in Keychain. Type here only to replace it.")
        .font(.caption2)
        .foregroundStyle(.secondary)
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
        viewModel.refreshModels()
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
          .font(.caption)
          .foregroundStyle(.red)
      }
      Button("Test connection") {
        viewModel.testConnection()
      }
      .disabled(viewModel.testState.loading)
    }
  }
}

#Preview {
  TranslationAISettingsView()
}
