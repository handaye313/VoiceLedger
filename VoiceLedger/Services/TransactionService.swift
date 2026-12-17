import Foundation
import SwiftData

/// 所有账单写入统一入口。AI 解析成功不等于记账成功，只有 save 成功才可提示用户。
@MainActor
enum TransactionService {
    enum ServiceError: LocalizedError {
        case emptyDrafts
        case saveFailed(String)

        var errorDescription: String? {
            switch self {
            case .emptyDrafts:
                return "没有可保存的账单"
            case .saveFailed(let reason):
                return "保存失败：\(reason)"
            }
        }
    }

    @discardableResult
    static func save(
        drafts: [TransactionDraft],
        categories: [Category],
        in context: ModelContext,
        inputType: TransactionInputType,
        originalText: String?,
        coordinate: Coordinate? = nil
    ) throws -> [LedgerTransaction] {
        let validDrafts = drafts.filter { $0.amount > 0 }
        guard !validDrafts.isEmpty else { throw ServiceError.emptyDrafts }

        var inserted: [LedgerTransaction] = []
        do {
            for draft in validDrafts {
                let category = categories.first { $0.name == draft.categoryName && $0.type == draft.type }
                    ?? categories.first { $0.name == "其他" && $0.type == draft.type }
                    ?? categories.first { $0.type == draft.type }

                let transaction = LedgerTransaction(
                    type: draft.type,
                    amount: draft.amount,
                    categoryID: category?.id ?? UUID(),
                    categoryName: category?.name ?? draft.categoryName,
                    transactionTime: draft.transactionTime,
                    paymentMethod: normalized(draft.paymentMethod),
                    merchant: normalized(draft.merchant),
                    remark: normalized(draft.remark),
                    inputType: inputType,
                    originalText: normalized(originalText),
                    latitude: coordinate?.latitude,
                    longitude: coordinate?.longitude
                )
                context.insert(transaction)
                inserted.append(transaction)
            }
            try context.save()
            return inserted
        } catch {
            context.rollback()
            throw ServiceError.saveFailed(error.localizedDescription)
        }
    }

    static func delete(_ transaction: LedgerTransaction, in context: ModelContext) throws {
        context.delete(transaction)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw ServiceError.saveFailed(error.localizedDescription)
        }
    }

    static func delete(_ transactions: [LedgerTransaction], in context: ModelContext) {
        for transaction in transactions {
            context.delete(transaction)
        }
        try? context.save()
    }

    static func deleteAll(in context: ModelContext) throws {
        do {
            let all = try context.fetch(FetchDescriptor<LedgerTransaction>())
            for transaction in all {
                context.delete(transaction)
            }
            try context.save()
        } catch {
            context.rollback()
            throw ServiceError.saveFailed(error.localizedDescription)
        }
    }

    static func saveChanges(in context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw ServiceError.saveFailed(error.localizedDescription)
        }
    }

    private static func normalized(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
