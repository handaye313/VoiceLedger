import Foundation
import SwiftData

/// 收支类型。
enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        }
    }
}

/// 录入方式。
enum TransactionInputType: String, Codable {
    case voice
    case manual

    var title: String {
        switch self {
        case .voice: return "语音"
        case .manual: return "手动"
        }
    }
}

/// 本地账单项。类名使用 LedgerTransaction 以避免与 SwiftUI.Transaction 冲突。
@Model
final class LedgerTransaction {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var amount: Decimal
    var categoryID: UUID
    var categoryName: String
    var transactionTime: Date
    var paymentMethod: String?
    var merchant: String?
    var remark: String?
    var inputTypeRaw: String
    var originalText: String?
    /// 记账时的设备经纬度，失败时为 nil。
    var latitude: Double?
    var longitude: Double?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        type: TransactionType,
        amount: Decimal,
        categoryID: UUID,
        categoryName: String,
        transactionTime: Date,
        paymentMethod: String? = nil,
        merchant: String? = nil,
        remark: String? = nil,
        inputType: TransactionInputType = .voice,
        originalText: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.typeRaw = type.rawValue
        self.amount = amount
        self.categoryID = categoryID
        self.categoryName = categoryName
        self.transactionTime = transactionTime
        self.paymentMethod = paymentMethod
        self.merchant = merchant
        self.remark = remark
        self.inputTypeRaw = inputType.rawValue
        self.originalText = originalText
        self.latitude = latitude
        self.longitude = longitude
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension LedgerTransaction {
    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }

    var inputType: TransactionInputType {
        get { TransactionInputType(rawValue: inputTypeRaw) ?? .voice }
        set { inputTypeRaw = newValue.rawValue }
    }

    /// 带符号的展示金额：收入为正、支出为负。
    var signedAmount: Decimal {
        type == .expense ? -amount : amount
    }

    var coordinate: Coordinate? {
        guard let latitude, let longitude else { return nil }
        return Coordinate(latitude: latitude, longitude: longitude)
    }
}
