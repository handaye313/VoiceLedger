import Foundation
import SwiftData

/// 账单分类。V1.0 使用预置分类。
@Model
final class Category {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRaw: String
    var icon: String
    var sort: Int
    var isDefault: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        type: TransactionType,
        icon: String,
        sort: Int,
        isDefault: Bool = true,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.icon = icon
        self.sort = sort
        self.isDefault = isDefault
        self.createdAt = createdAt
    }
}

extension Category {
    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }
}

/// 提供给 AI 与校验逻辑的分类快照，避免在服务层持有 SwiftData 模型。
struct CategoryOption: Equatable {
    let name: String
    let type: TransactionType
}
