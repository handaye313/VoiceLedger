import Foundation

/// 经过校验、尚未写入数据库的账单草稿。
struct TransactionDraft: Identifiable, Equatable {
    let id: UUID
    var type: TransactionType
    var amount: Decimal
    var categoryName: String
    var transactionTime: Date
    var paymentMethod: String?
    var merchant: String?
    var remark: String?
    var confidence: Double?

    init(
        id: UUID = UUID(),
        type: TransactionType,
        amount: Decimal,
        categoryName: String,
        transactionTime: Date,
        paymentMethod: String? = nil,
        merchant: String? = nil,
        remark: String? = nil,
        confidence: Double? = nil
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.categoryName = categoryName
        self.transactionTime = transactionTime
        self.paymentMethod = paymentMethod
        self.merchant = merchant
        self.remark = remark
        self.confidence = confidence
    }
}

/// 将 AI 返回结果转换为可保存的草稿，并判断是否需要用户确认。
enum AIValidator {
    struct Outcome {
        let drafts: [TransactionDraft]
        let needConfirm: Bool
    }

    static func outcome(
        from result: AIParseResult,
        categories: [CategoryOption],
        now: Date = .now
    ) -> Outcome {
        guard result.success else {
            return Outcome(drafts: [], needConfirm: false)
        }

        var drafts: [TransactionDraft] = []
        var needsConfirm = result.needConfirm

        for item in result.transactions {
            var type = parseType(item.type)
            var amount = item.amount ?? 0
            if amount < 0 {
                amount = -amount
                if type == nil { type = .expense }
            }

            let resolvedType = type ?? .expense
            let categoryName = resolveCategoryName(
                raw: item.category,
                type: resolvedType,
                categories: categories
            )

            if type == nil || amount <= 0 {
                needsConfirm = true
            }

            drafts.append(
                TransactionDraft(
                    type: resolvedType,
                    amount: amount,
                    categoryName: categoryName,
                    transactionTime: item.transactionTime ?? now,
                    paymentMethod: item.paymentMethod,
                    merchant: item.merchant,
                    remark: item.remark,
                    confidence: item.confidence
                )
            )
        }

        if drafts.isEmpty {
            needsConfirm = true
        }

        return Outcome(drafts: drafts, needConfirm: needsConfirm)
    }

    static func parseType(_ raw: String?) -> TransactionType? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty else { return nil }
        switch raw {
        case "expense", "支出", "消费", "花费":
            return .expense
        case "income", "收入", "入账":
            return .income
        default:
            return nil
        }
    }

    private static func resolveCategoryName(
        raw: String?,
        type: TransactionType,
        categories: [CategoryOption]
    ) -> String {
        let name = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !name.isEmpty,
           categories.contains(where: { $0.name == name && $0.type == type }) {
            return name
        }
        if categories.contains(where: { $0.name == "其他" && $0.type == type }) {
            return "其他"
        }
        return categories.first(where: { $0.type == type })?.name ?? "其他"
    }
}
