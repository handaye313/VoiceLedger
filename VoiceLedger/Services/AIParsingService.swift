import Foundation

struct AIServiceConfig {
    let baseURL: String
    let modelName: String
    let temperature: Double
    let timeout: TimeInterval
    let apiKey: String
}

enum AIError: LocalizedError {
    case invalidURL
    case missingAPIKey
    case invalidRequest(String)
    case http(status: Int, message: String)
    case emptyResponse
    case invalidResponse
    case timeout
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "API 地址无效，请检查设置中的 Base URL"
        case .missingAPIKey:
            return "尚未配置 API Key，请先在设置中填写"
        case .invalidRequest(let message):
            return message
        case .http(let status, let message):
            return "请求失败（HTTP \(status)）：\(message)"
        case .emptyResponse:
            return "模型返回内容为空，请重试"
        case .invalidResponse:
            return "AI 返回格式错误，请重试"
        case .timeout:
            return "AI 请求超时，请稍后重试"
        case .network(let message):
            return "网络请求失败：\(message)"
        }
    }
}

/// 兼容 OpenAI Chat Completions 格式的大模型解析服务。
final class AIParsingService {
    func parse(
        text: String,
        categories: [CategoryOption],
        now: Date = .now,
        config: AIServiceConfig
    ) async throws -> AIParseResult {
        let messages = [
            ChatMessage(role: "system", content: Self.systemPrompt(categories: categories, now: now)),
            ChatMessage(role: "user", content: text)
        ]
        let content = try await complete(messages: messages, config: config, jsonMode: true)
        guard let json = Self.extractJSON(from: content) else {
            throw AIError.invalidResponse
        }
        do {
            return try JSONDecoder().decode(AIParseResult.self, from: Data(json.utf8))
        } catch {
            throw AIError.invalidResponse
        }
    }

    /// AI 汇总页问答：携带本地账单统计数据与最近几轮对话，返回自然语言回答（非 JSON）。
    func ask(
        question: String,
        dataContext: String,
        history: [(question: String, answer: String)],
        config: AIServiceConfig,
        now: Date = .now
    ) async throws -> String {
        var messages = [
            ChatMessage(role: "system", content: Self.summarySystemPrompt(now: now) + "\n\n" + dataContext)
        ]
        for turn in history {
            messages.append(ChatMessage(role: "user", content: turn.question))
            messages.append(ChatMessage(role: "assistant", content: turn.answer))
        }
        messages.append(ChatMessage(role: "user", content: question))
        return try await complete(messages: messages, config: config, jsonMode: false)
    }

    /// 用一条极短请求验证地址、Key 与模型是否可用。
    @discardableResult
    func testConnection(config: AIServiceConfig) async throws -> String {
        let messages = [
            ChatMessage(role: "system", content: "你是连接测试助手，只回复 OK。"),
            ChatMessage(role: "user", content: "连接测试")
        ]
        return try await complete(messages: messages, config: config, jsonMode: false, maxTokens: 32)
    }

    /// 获取服务端可用模型列表（OpenAI 兼容的 GET /models）。
    func fetchModels(config: AIServiceConfig) async throws -> [String] {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.missingAPIKey }

        let url = try Self.modelsEndpoint(baseURL: config.baseURL)

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        let timeout = max(10, min(config.timeout, 30))
        sessionConfiguration.timeoutIntervalForRequest = timeout
        sessionConfiguration.timeoutIntervalForResource = timeout
        let session = URLSession(configuration: sessionConfiguration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let urlError as URLError {
            switch urlError.code {
            case .timedOut:
                throw AIError.timeout
            case .notConnectedToInternet, .networkConnectionLost:
                throw AIError.network("网络连接不可用")
            default:
                throw AIError.network(urlError.localizedDescription)
            }
        } catch {
            throw AIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 404 {
                throw AIError.invalidRequest("该接口不支持获取模型列表，请手动填写模型名称")
            }
            throw AIError.http(status: http.statusCode, message: Self.errorMessage(from: data))
        }

        return try Self.parseModels(from: data)
    }

    /// 解析 GET /models 返回体，去重并排序。
    static func parseModels(from data: Data) throws -> [String] {
        let decoded: ModelListResponse
        do {
            decoded = try JSONDecoder().decode(ModelListResponse.self, from: data)
        } catch {
            throw AIError.invalidRequest("模型列表格式无法识别，请手动填写模型名称")
        }

        let models = decoded.data
            .map { $0.id.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var seen = Set<String>()
        let unique = models.filter { seen.insert($0).inserted }.sorted()

        guard !unique.isEmpty else {
            throw AIError.invalidRequest("接口未返回任何模型")
        }
        return unique
    }

    private func complete(
        messages: [ChatMessage],
        config: AIServiceConfig,
        jsonMode: Bool,
        maxTokens: Int? = nil
    ) async throws -> String {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.missingAPIKey }
        let model = config.modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw AIError.invalidRequest("请填写模型名称") }

        let url = try Self.endpoint(baseURL: config.baseURL)

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.timeoutIntervalForRequest = max(5, config.timeout)
        sessionConfiguration.timeoutIntervalForResource = max(5, config.timeout)
        let session = URLSession(configuration: sessionConfiguration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let body = ChatRequestBody(
            model: model,
            temperature: config.temperature,
            messages: messages,
            responseFormat: jsonMode ? ChatRequestBody.ResponseFormat(type: "json_object") : nil,
            maxTokens: maxTokens
        )

        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw AIError.invalidRequest("请求参数编码失败")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let urlError as URLError {
            switch urlError.code {
            case .timedOut:
                throw AIError.timeout
            case .notConnectedToInternet, .networkConnectionLost:
                throw AIError.network("网络连接不可用")
            default:
                throw AIError.network(urlError.localizedDescription)
            }
        } catch {
            throw AIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            // 部分兼容接口不支持 response_format，退回普通模式重试一次。
            if http.statusCode == 400, jsonMode {
                return try await complete(messages: messages, config: config, jsonMode: false, maxTokens: maxTokens)
            }
            throw AIError.http(status: http.statusCode, message: Self.errorMessage(from: data))
        }

        let decoded: ChatResponse
        do {
            decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        } catch {
            throw AIError.invalidResponse
        }

        guard let content = decoded.choices.first?.message.content?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !content.isEmpty else {
            throw AIError.emptyResponse
        }
        return content
    }

    // MARK: - Prompt

    /// AI 汇总页问答的系统提示词，与记账解析提示词分开维护。
    static func summarySystemPrompt(now: Date) -> String {
        """
        你是个人记账 App「Voice Ledger」的财务问答助手。
        系统提示之后附带了用户本地的账单统计数据，回答时必须优先依据这些真实数据，不允许编造数据；数据未覆盖的问题请如实说明。
        用简洁的中文回答，可适当分点；涉及金额时保留两位小数并带 ¥ 前缀，使用等宽数字格式（如 ¥1,234.56）。
        当前时间：\(DateDisplay.full(now))
        """
    }

    static func systemPrompt(categories: [CategoryOption], now: Date) -> String {
        let expense = categories.filter { $0.type == .expense }.map(\.name).joined(separator: "、")
        let income = categories.filter { $0.type == .income }.map(\.name).joined(separator: "、")
        let nowText = DateDisplay.full(now)

        return """
        你是一个专业的个人记账助手。
        你的工作是将用户的自然语言描述转换成标准账单数据。

        当前时间：\(nowText)
        可用支出分类：\(expense)
        可用收入分类：\(income)

        要求：
        1. 准确识别收入和支出，type 只能是 "expense" 或 "income"。
        2. amount 必须提取为数字。
        3. 识别用户描述中的时间，格式为 "yyyy-MM-dd'T'HH:mm:ss"；时间未明确时使用当前系统时间。
        4. category 必须从对应类型的分类列表中选择；无法判断时使用「其他」。
        5. 无法识别的字段返回 null，不允许虚构金额、支付方式、商户、备注等信息。
        6. 只返回合法 JSON，不允许返回 Markdown、代码块或任何解释文字。
        7. 返回结构必须为：
        {"success":true,"needConfirm":false,"message":"解析成功","transactions":[{"type":"expense","amount":35.0,"category":"餐饮","transactionTime":"2026-12-04T12:30:00","paymentMethod":"微信","merchant":null,"remark":"午餐","confidence":0.95}]}
        8. 如果内容不是记账行为，返回：
        {"success":false,"needConfirm":false,"message":"没有识别到有效的记账信息","transactions":[]}
        9. 如果一句话包含多个独立交易，返回多个 transaction 对象。
        10. 如果金额或交易含义不明确，将 needConfirm 设为 true。
        """
    }

    // MARK: - Helpers

    static func endpoint(baseURL: String) throws -> URL {
        var text = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AIError.invalidURL }
        while text.hasSuffix("/") {
            text.removeLast()
        }

        guard var components = URLComponents(string: text),
              let scheme = components.scheme,
              ["http", "https"].contains(scheme.lowercased()),
              components.host != nil else {
            throw AIError.invalidURL
        }

        if components.path.hasSuffix("/chat/completions") {
            guard let url = components.url else { throw AIError.invalidURL }
            return url
        }

        if components.path.isEmpty || components.path == "/" {
            components.path = "/v1/chat/completions"
        } else {
            components.path += "/chat/completions"
        }

        guard let url = components.url else { throw AIError.invalidURL }
        return url
    }

    /// 由 Base URL 推导 GET /models 地址。
    /// 支持填写到 /v1、填写完整 /chat/completions，或直接填写基础域名。
    static func modelsEndpoint(baseURL: String) throws -> URL {
        var text = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AIError.invalidURL }
        while text.hasSuffix("/") {
            text.removeLast()
        }

        guard var components = URLComponents(string: text),
              let scheme = components.scheme,
              ["http", "https"].contains(scheme.lowercased()),
              components.host != nil else {
            throw AIError.invalidURL
        }

        var path = components.path

        for suffix in ["/chat/completions", "/completions"] {
            if path.hasSuffix(suffix) {
                path.removeLast(suffix.count)
            }
        }
        while path.hasSuffix("/") {
            path.removeLast()
        }

        if path.isEmpty || path == "/" {
            path = "/v1/models"
        } else {
            path += "/models"
        }

        components.path = path
        components.query = nil

        guard let url = components.url else { throw AIError.invalidURL }
        return url
    }

    static func extractJSON(from text: String) -> String? {
        var content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if content.hasPrefix("```") {
            if let firstNewline = content.firstIndex(of: "\n") {
                content = String(content[content.index(after: firstNewline)...])
            }
            if let closing = content.range(of: "```", options: .backwards) {
                content = String(content[..<closing.lowerBound])
            }
        }
        guard let start = content.firstIndex(of: "{"),
              let end = content.lastIndex(of: "}"),
              start <= end else {
            return nil
        }
        return String(content[start...end])
    }

    private static func errorMessage(from data: Data) -> String {
        struct ErrorBody: Decodable {
            struct Detail: Decodable { let message: String? }
            let error: Detail?
            let message: String?
        }
        if let body = try? JSONDecoder().decode(ErrorBody.self, from: data) {
            if let message = body.error?.message, !message.isEmpty { return message }
            if let message = body.message, !message.isEmpty { return message }
        }
        let raw = String(data: data, encoding: .utf8) ?? ""
        return String(raw.prefix(300))
    }
}

// MARK: - Request / Response

private struct ChatMessage: Codable {
    let role: String
    let content: String
}

private struct ChatRequestBody: Encodable {
    struct ResponseFormat: Encodable {
        let type: String
    }

    let model: String
    let temperature: Double
    let messages: [ChatMessage]
    let responseFormat: ResponseFormat?
    let maxTokens: Int?

    enum CodingKeys: String, CodingKey {
        case model, temperature, messages
        case responseFormat = "response_format"
        case maxTokens = "max_tokens"
    }
}

private struct ChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String?
        }
        let message: Message
    }
    let choices: [Choice]
}

private struct ModelListResponse: Decodable {
    struct ModelItem: Decodable {
        let id: String
    }
    let data: [ModelItem]

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        data = container.tolerant([ModelItem].self, forKey: .data) ?? []
    }
}
