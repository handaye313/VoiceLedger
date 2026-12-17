import Foundation
import SwiftData

enum AIConfigDefaults {
    static let baseURL = "https://api.deepseek.com"
    static let modelName = "deepseek-chat"
    static let temperature = 0.2
    static let timeout = 30

    // 早期版本的默认值，用于把未修改过的配置迁移到 DeepSeek。
    static let legacyBaseURL = "https://api.openai.com/v1"
    static let legacyModelName = "gpt-4o-mini"
}

/// AI 模型配置。API Key 不存于此表，单独保存在 Keychain 中。
@Model
final class AIConfig {
    @Attribute(.unique) var id: UUID
    var baseURL: String
    var modelName: String
    var temperature: Double
    var timeout: Int
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        baseURL: String = AIConfigDefaults.baseURL,
        modelName: String = AIConfigDefaults.modelName,
        temperature: Double = AIConfigDefaults.temperature,
        timeout: Int = AIConfigDefaults.timeout,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.baseURL = baseURL
        self.modelName = modelName
        self.temperature = temperature
        self.timeout = timeout
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
