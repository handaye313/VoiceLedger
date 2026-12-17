import Foundation

/// 把本地账单实时聚合为纯文本上下文，供 AI 汇总页的大模型回答时参考。
/// 数据始终来自本地库，模型只负责解读，不编造数据。
enum SummaryContextBuilder {
    static func build(
        transactions: [LedgerTransaction],
        now: Date = .now,
        calendar: Calendar = .current,
        recentLimit: Int = 20
    ) -> String {
        var lines: [String] = []

        let today = StatisticsService.daySummary(for: transactions, containing: now, calendar: calendar)
        let week = StatisticsService.summary(for: transactions, in: .weekOfYear, of: now, calendar: calendar)
        let month = StatisticsService.monthSummary(for: transactions, containing: now, calendar: calendar)

        lines.append("【近期收支汇总】")
        lines.append("今日（\(DateDisplay.day(now))）：收入 \(AmountFormatter.currency(today.income))，支出 \(AmountFormatter.currency(today.expense))")
        lines.append(
            "本周（\(rangeText(.weekOfYear, of: now, calendar: calendar))）：收入 \(AmountFormatter.currency(week.income))，支出 \(AmountFormatter.currency(week.expense))"
        )
        lines.append(
            "本月（\(DateDisplay.month(now))）：收入 \(AmountFormatter.currency(month.income))，支出 \(AmountFormatter.currency(month.expense))，结余 \(AmountFormatter.currency(month.balance))"
        )

        let weekCategories = categoryBreakdown(transactions: transactions, in: .weekOfYear, of: now, calendar: calendar)
        let monthCategories = categoryBreakdown(transactions: transactions, in: .month, of: now, calendar: calendar)
        lines.append("")
        lines.append("【本周支出分类】")
        lines.append(categoryLines(weekCategories, total: week.expense))
        lines.append("【本月支出分类】")
        lines.append(categoryLines(monthCategories, total: month.expense))

        let recent = transactions
            .sorted { $0.transactionTime > $1.transactionTime }
            .prefix(recentLimit)
        lines.append("")
        lines.append("【最近账单】（最新在前，最多 \(recentLimit) 笔）")
        lines.append(recent.isEmpty ? "暂无账单" : recent.map(transactionLine).joined(separator: "\n"))

        return lines.joined(separator: "\n")
    }

    /// 某周期内的支出分类汇总，按金额降序。
    static func categoryBreakdown(
        transactions: [LedgerTransaction],
        in component: Calendar.Component,
        of date: Date,
        calendar: Calendar
    ) -> [(name: String, amount: Decimal)] {
        var amounts: [String: Decimal] = [:]
        for transaction in transactions
        where transaction.type == .expense
            && calendar.isDate(transaction.transactionTime, equalTo: date, toGranularity: component) {
            amounts[transaction.categoryName, default: 0] += transaction.amount
        }
        return amounts
            .map { (name: $0.key, amount: $0.value) }
            .sorted { $0.amount > $1.amount }
    }

    private static func categoryLines(_ categories: [(name: String, amount: Decimal)], total: Decimal) -> String {
        guard !categories.isEmpty else { return "暂无支出" }
        return categories.map { category in
            let ratio: Int
            if total > 0 {
                let percent = NSDecimalNumber(decimal: category.amount)
                    .dividing(by: NSDecimalNumber(decimal: total))
                    .doubleValue * 100
                ratio = Int(percent.rounded())
            } else {
                ratio = 0
            }
            return "- \(category.name)：\(AmountFormatter.currency(category.amount))（占比 \(ratio)%）"
        }.joined(separator: "\n")
    }

    private static func transactionLine(_ transaction: LedgerTransaction) -> String {
        var parts: [String] = [
            itemTime.string(from: transaction.transactionTime),
            transaction.type.title,
            transaction.categoryName,
            AmountFormatter.signed(transaction.amount, type: transaction.type)
        ]
        if let merchant = transaction.merchant, !merchant.isEmpty {
            parts.append("商户：\(merchant)")
        }
        if let remark = transaction.remark, !remark.isEmpty {
            parts.append("备注：\(remark)")
        }
        return "- " + parts.joined(separator: " ")
    }

    private static func rangeText(
        _ component: Calendar.Component,
        of date: Date,
        calendar: Calendar
    ) -> String {
        guard let interval = calendar.dateInterval(of: component, for: date) else {
            return DateDisplay.day(date)
        }
        return "\(DateDisplay.day(interval.start)) ~ \(DateDisplay.day(interval.end.addingTimeInterval(-1)))"
    }

    private static let itemTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .current
        formatter.dateFormat = "M-d HH:mm"
        return formatter
    }()
}
