import Foundation

/// 金额展示统一入口：¥ 前缀、两位小数、千分位。
enum AmountFormatter {
    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter
    }()

    /// 不带货币符号的数字，如 3,286.50。
    static func number(_ value: Decimal) -> String {
        let absolute = value < 0 ? -value : value
        return numberFormatter.string(from: NSDecimalNumber(decimal: absolute)) ?? "0.00"
    }

    /// 带 ¥ 的金额，负数显示为 -¥35.00。
    static func currency(_ value: Decimal) -> String {
        let negative = value < 0
        return (negative ? "-" : "") + "¥" + number(value)
    }

    /// 收入显示 +，支出显示 -。
    static func signed(_ value: Decimal, type: TransactionType) -> String {
        let prefix = type == .expense ? "-" : "+"
        return prefix + "¥" + number(value)
    }

    /// 纯数字字符串，用于编辑框回填。
    static func editingString(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value)
        return number.stringValue
    }

    /// 解析编辑框输入的金额，支持千分位与中文逗号。
    static func parse(_ text: String) -> Decimal? {
        let cleaned = text
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "¥", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return Decimal(string: cleaned)
    }
}
