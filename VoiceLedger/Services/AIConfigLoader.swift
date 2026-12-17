import Foundation
import SwiftData

/// 从本地库与 Keychain 组装 AI 服务配置，供首页语音记账与 AI 汇总共用。
enum AIConfigLoader {
    static func load(context: ModelContext) throws -> AIServiceConfig {
        guard let config = try context.fetch(FetchDescriptor<AIConfig>()).first else {
            throw AIError.invalidRequest("尚未创建 AI 配置")
        }
        guard let key = KeychainManager.loadAPIKey(), !key.isEmpty else {
            throw AIError.missingAPIKey
        }
        return AIServiceConfig(
            baseURL: config.baseURL,
            modelName: config.modelName,
            temperature: config.temperature,
            timeout: TimeInterval(config.timeout),
            apiKey: key
        )
    }
}
