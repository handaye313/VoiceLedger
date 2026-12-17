import SwiftUI
import SwiftData

struct AIConfigView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \AIConfig.createdAt) private var configs: [AIConfig]

    @State private var baseURL = ""
    @State private var apiKey = ""
    @State private var modelName = ""
    @State private var temperature: Double = 0.2
    @State private var timeout: Int = 30

    @State private var didLoad = false
    @State private var isTesting = false

    // 模型列表：配置好地址与 Key 后可拉取，供用户直接选择。
    @State private var isLoadingModels = false
    @State private var availableModels: [String] = []
    @State private var modelFetchError: String?

    // 只保留一个 alert：同一视图层级挂多个 alert 时 SwiftUI 可能反复弹出。
    private enum AlertKind { case saved, testResult }
    @State private var alertKind: AlertKind = .saved
    @State private var alertMessage = ""
    @State private var isShowingAlert = false

    private var canSave: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canFetchModels: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !effectiveAPIKey.isEmpty
    }

    /// 输入框为空时回退到已保存的 Key，方便只改地址后重新拉取。
    private var effectiveAPIKey: String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? (KeychainManager.loadAPIKey() ?? "") : trimmed
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                configCard
                testButton
                hintCard
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, 24)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("AI 模型配置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") { save() }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
        }
        .onAppear(perform: loadIfNeeded)
        .alert(alertKind == .saved ? "已保存" : "连接测试", isPresented: $isShowingAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var configCard: some View {
        VStack(spacing: 14) {
            inputRow("API Base URL", text: $baseURL, placeholder: AIConfigDefaults.baseURL, isSecure: false)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)

            Divider().opacity(0.4)

            HStack {
                fieldTitle("API Key")
                Spacer()
                SecureField("sk-...", text: $apiKey)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.surfaceText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    inputRow(
                        "模型名称",
                        text: $modelName,
                        placeholder: AIConfigDefaults.modelName,
                        isSecure: false
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    Button {
                        loadModels()
                    } label: {
                        Group {
                            if isLoadingModels {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                        }
                        .foregroundStyle(Theme.primary)
                        .frame(width: 30, height: 30)
                        .background(Theme.glassFill, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.primary.opacity(0.2), lineWidth: 1))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .disabled(isLoadingModels || !canFetchModels)
                    .accessibilityLabel("获取模型列表")
                }

                if !availableModels.isEmpty {
                    modelChips
                }

                if let modelFetchError {
                    Text(modelFetchError)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.error)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    fieldTitle("温度")
                    Spacer()
                    Text(String(format: "%.2f", temperature))
                        .font(.amount(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.primary)
                }
                Slider(value: $temperature, in: 0...1, step: 0.05)
                    .tint(Theme.primary)
            }

            Divider().opacity(0.4)

            Stepper(value: $timeout, in: 5...120, step: 5) {
                HStack {
                    fieldTitle("超时时间")
                    Spacer()
                    Text("\(timeout) 秒")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.primary)
                }
            }
        }
        .glassCard(padding: 16, cornerRadius: 22, useMaterial: false)
    }

    /// 拉取到的模型以横向滚动的胶囊展示，点击即填入模型名称。
    private var modelChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableModels, id: \.self) { model in
                    let selected = model == modelName
                    Button {
                        modelName = model
                    } label: {
                        Text(model)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(selected ? .white : Theme.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background {
                                Capsule()
                                    .fill(selected ? AnyShapeStyle(Theme.primary) : AnyShapeStyle(Theme.glassFill))
                            }
                            .overlay(
                                Capsule().strokeBorder(
                                    selected ? .clear : Theme.primary.opacity(0.25),
                                    lineWidth: 1
                                )
                            )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(.vertical, 2)
        }
        .frame(height: 32)
    }

    private var testButton: some View {
        Button {
            testConnection()
        } label: {
            HStack(spacing: 8) {
                if isTesting {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "bolt.horizontal.circle")
                        .font(.system(size: 15, weight: .medium))
                }
                Text(isTesting ? "测试中…" : "测试模型连接")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(Theme.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.glassFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.primary.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(isTesting || !canSave)
    }

    private var hintCard: some View {
        Text("默认接入 DeepSeek（模型 deepseek-chat）。也可填写任意兼容 OpenAI Chat Completions 格式的接口：Base URL 可到 /v1，也可直接填写完整的 /chat/completions 地址。填好地址与 Key 后点模型名称右侧的刷新按钮，可拉取服务端模型列表直接选择。API Key 通过系统 Keychain 保存，不写入数据库。")
            .font(.system(size: 11, weight: .regular))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: 16, cornerRadius: 20, useMaterial: false)
    }

    private func fieldTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
    }

    private func inputRow(_ title: String, text: Binding<String>, placeholder: String, isSecure: Bool) -> some View {
        HStack {
            fieldTitle(title)
            Spacer(minLength: 12)
            if isSecure {
                SecureField(placeholder, text: text)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.surfaceText)
            } else {
                TextField(placeholder, text: text)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.surfaceText)
            }
        }
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        if let config = configs.first {
            baseURL = config.baseURL
            modelName = config.modelName
            temperature = config.temperature
            timeout = config.timeout
        }
        apiKey = KeychainManager.loadAPIKey() ?? ""
    }

    private func save() {
        let config: AIConfig
        if let existing = configs.first {
            config = existing
        } else {
            let created = AIConfig()
            modelContext.insert(created)
            config = created
        }

        config.baseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        config.modelName = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        config.temperature = temperature
        config.timeout = timeout
        config.updatedAt = .now
        KeychainManager.saveAPIKey(apiKey)

        do {
            try modelContext.save()
            presentAlert(.saved, message: "AI 配置与 API Key 已保存。")
        } catch {
            presentAlert(.testResult, message: "保存失败：\(error.localizedDescription)")
        }
    }

    private func presentAlert(_ kind: AlertKind, message: String) {
        alertKind = kind
        alertMessage = message
        isShowingAlert = true
    }

    /// 用当前填写的地址和 Key 拉取可用模型列表。
    private func loadModels() {
        isLoadingModels = true
        modelFetchError = nil

        let config = AIServiceConfig(
            baseURL: baseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            modelName: modelName.trimmingCharacters(in: .whitespacesAndNewlines),
            temperature: temperature,
            timeout: TimeInterval(timeout),
            apiKey: effectiveAPIKey
        )

        Task {
            do {
                let models = try await AIParsingService().fetchModels(config: config)
                availableModels = models
                // 当前模型不在列表中时自动选中第一个，避免空选项。
                if !models.contains(modelName), let first = models.first {
                    modelName = first
                }
            } catch {
                availableModels = []
                modelFetchError = error.localizedDescription
            }
            isLoadingModels = false
        }
    }

    private func testConnection() {
        isTesting = true

        let config = AIServiceConfig(
            baseURL: baseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            modelName: modelName.trimmingCharacters(in: .whitespacesAndNewlines),
            temperature: temperature,
            timeout: TimeInterval(timeout),
            apiKey: effectiveAPIKey
        )

        Task {
            let message: String
            do {
                let reply = try await AIParsingService().testConnection(config: config)
                message = "连接成功，模型返回：\(reply)"
            } catch {
                message = error.localizedDescription
            }
            isTesting = false
            presentAlert(.testResult, message: message)
        }
    }
}
