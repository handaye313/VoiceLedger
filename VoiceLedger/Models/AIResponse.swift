import Foundation

/// 大模型返回的统一结构。
struct AIParseResult: Decodable {
    let success: Bool
    let needConfirm: Bool
    let message: String
    let transactions: [AITransaction]

    private enum CodingKeys: String, CodingKey {
        case success, needConfirm, message, transactions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        success = container.tolerant(Bool.self, forKey: .success) ?? false
        needConfirm = container.tolerant(Bool.self, forKey: .needConfirm) ?? false
        message = container.tolerant(String.self, forKey: .message) ?? ""
        transactions = container.tolerant([AITransaction].self, forKey: .transactions) ?? []
    }
}

/// 大模型返回的单笔交易。
struct AITransaction: Decodable {
    let type: String?
    let amount: Decimal?
    let category: String?
    let transactionTime: Date?
    let paymentMethod: String?
    let merchant: String?
    let remark: String?
    let confidence: Double?

    private enum CodingKeys: String, CodingKey {
        case type, amount, category, transactionTime
        case paymentMethod, merchant, remark, confidence
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = container.tolerant(String.self, forKey: .type)
        category = container.tolerant(String.self, forKey: .category)
        paymentMethod = container.tolerant(String.self, forKey: .paymentMethod)
        merchant = container.tolerant(String.self, forKey: .merchant)
        remark = container.tolerant(String.self, forKey: .remark)
        confidence = container.tolerant(Double.self, forKey: .confidence)
        amount = Self.decodeAmount(from: container)
        transactionTime = Self.decodeDate(from: container)
    }

    private static func decodeAmount(from container: KeyedDecodingContainer<CodingKeys>) -> Decimal? {
        if let value = container.tolerant(Decimal.self, forKey: .amount) {
            return value
        }
        if let text = container.tolerant(String.self, forKey: .amount),
           let value = Decimal(string: text) {
            return value
        }
        if let value = container.tolerant(Int.self, forKey: .amount) {
            return Decimal(value)
        }
        if let value = container.tolerant(Double.self, forKey: .amount) {
            return Decimal(string: String(value))
        }
        return nil
    }

    private static func decodeDate(from container: KeyedDecodingContainer<CodingKeys>) -> Date? {
        if let text = container.tolerant(String.self, forKey: .transactionTime) {
            return DateParsing.parse(text)
        }
        if let timestamp = container.tolerant(Double.self, forKey: .transactionTime) {
            return Date(timeIntervalSince1970: timestamp)
        }
        return nil
    }
}

extension KeyedDecodingContainer {
    /// 类型不匹配或字段缺失时返回 nil，而不是让整个解码失败。
    func tolerant<T: Decodable>(_ type: T.Type, forKey key: Key) -> T? {
        (try? decodeIfPresent(type, forKey: key)) ?? nil
    }
}
