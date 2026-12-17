import Foundation

/// 将本地账单导出为 JSON 或 CSV 临时文件，供系统分享面板使用。
enum ExportService {
    struct ExportRecord: Encodable {
        let id: UUID
        let type: String
        let amount: String
        let category: String
        let transactionTime: String
        let paymentMethod: String?
        let merchant: String?
        let remark: String?
        let latitude: Double?
        let longitude: Double?
        let inputType: String
        let createdAt: String
    }

    static func exportJSON(_ transactions: [LedgerTransaction]) throws -> URL {
        let records = transactions
            .sorted { $0.transactionTime > $1.transactionTime }
            .map { transaction in
                ExportRecord(
                    id: transaction.id,
                    type: transaction.type.rawValue,
                    amount: NSDecimalNumber(decimal: transaction.amount).stringValue,
                    category: transaction.categoryName,
                    transactionTime: DateDisplay.full(transaction.transactionTime),
                    paymentMethod: transaction.paymentMethod,
                    merchant: transaction.merchant,
                    remark: transaction.remark,
                    latitude: transaction.latitude,
                    longitude: transaction.longitude,
                    inputType: transaction.inputType.rawValue,
                    createdAt: DateDisplay.full(transaction.createdAt)
                )
            }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(records)

        let url = fileURL(extension: "json")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func exportCSV(_ transactions: [LedgerTransaction]) throws -> URL {
        var lines = ["交易时间,类型,金额,分类,支付方式,商户,备注,纬度,经度,录入方式"]

        for transaction in transactions.sorted(by: { $0.transactionTime < $1.transactionTime }) {
            let fields = [
                DateDisplay.full(transaction.transactionTime),
                transaction.type.title,
                NSDecimalNumber(decimal: transaction.amount).stringValue,
                transaction.categoryName,
                transaction.paymentMethod ?? "",
                transaction.merchant ?? "",
                transaction.remark ?? "",
                transaction.latitude.map { String(format: "%.6f", $0) } ?? "",
                transaction.longitude.map { String(format: "%.6f", $0) } ?? "",
                transaction.inputType.title
            ]
            lines.append(fields.map(escapeCSV).joined(separator: ","))
        }

        // 带 BOM，保证 Excel 正确识别中文。
        let content = "\u{FEFF}" + lines.joined(separator: "\n")
        let url = fileURL(extension: "csv")
        try Data(content.utf8).write(to: url, options: .atomic)
        return url
    }

    private static func fileURL(extension ext: String) -> URL {
        let name = "VoiceLedger-export-\(DateDisplay.fileStamp()).\(ext)"
        return FileManager.default.temporaryDirectory.appendingPathComponent(name)
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
