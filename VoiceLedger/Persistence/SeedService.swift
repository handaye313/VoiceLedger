import Foundation
import SwiftData

/// 首次启动时写入预置分类与默认 AI 配置。
@MainActor
enum SeedService {
    private static let expenseCategories: [(name: String, icon: String)] = [
        ("餐饮", "fork.knife"),
        ("交通", "tram.fill"),
        ("购物", "bag.fill"),
        ("住房", "house.fill"),
        ("娱乐", "gamecontroller.fill"),
        ("医疗", "cross.case.fill"),
        ("教育", "graduationcap.fill"),
        ("通讯", "phone.fill"),
        ("日用品", "cart.fill"),
        ("人情往来", "gift.fill"),
        ("其他", "ellipsis.circle.fill")
    ]

    private static let incomeCategories: [(name: String, icon: String)] = [
        ("工资", "banknote.fill"),
        ("奖金", "star.fill"),
        ("投资收益", "chart.line.uptrend.xyaxis"),
        ("兼职收入", "briefcase.fill"),
        ("退款", "arrow.uturn.backward.circle.fill"),
        ("其他", "ellipsis.circle.fill")
    ]

    static func seedIfNeeded(in context: ModelContext) {
        do {
            if try context.fetchCount(FetchDescriptor<Category>()) == 0 {
                insertCategories(expenseCategories, type: .expense, in: context)
                insertCategories(incomeCategories, type: .income, in: context)
            }
            if let config = try context.fetch(FetchDescriptor<AIConfig>()).first {
                migrateLegacyDefaults(config)
            } else {
                context.insert(AIConfig())
            }
            try context.save()
        } catch {
            // 预置失败不阻塞 App 启动，记录日志便于排查。
            print("[SeedService] 初始化数据失败：\(error)")
        }
    }

    /// 仅当用户从未修改过旧版默认配置时，才迁移为 DeepSeek 默认值。
    private static func migrateLegacyDefaults(_ config: AIConfig) {
        guard config.baseURL == AIConfigDefaults.legacyBaseURL,
              config.modelName == AIConfigDefaults.legacyModelName else {
            return
        }
        config.baseURL = AIConfigDefaults.baseURL
        config.modelName = AIConfigDefaults.modelName
        config.updatedAt = .now
    }

    private static func insertCategories(
        _ definitions: [(name: String, icon: String)],
        type: TransactionType,
        in context: ModelContext
    ) {
        for (index, definition) in definitions.enumerated() {
            context.insert(
                Category(
                    name: definition.name,
                    type: type,
                    icon: definition.icon,
                    sort: index
                )
            )
        }
    }
}
