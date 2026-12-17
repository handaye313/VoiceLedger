import Foundation

struct PeriodSummary: Equatable {
    var income: Decimal = 0
    var expense: Decimal = 0

    var balance: Decimal { income - expense }
    var isEmpty: Bool { income == 0 && expense == 0 }
}

/// 统计全部从本地账单实时聚合，不依赖统计表。
enum StatisticsService {
    static func summary(
        for transactions: [LedgerTransaction],
        in component: Calendar.Component,
        of date: Date,
        calendar: Calendar = .current
    ) -> PeriodSummary {
        transactions
            .filter { calendar.isDate($0.transactionTime, equalTo: date, toGranularity: component) }
            .reduce(into: PeriodSummary()) { summary, transaction in
                switch transaction.type {
                case .income: summary.income += transaction.amount
                case .expense: summary.expense += transaction.amount
                }
            }
    }

    static func monthSummary(
        for transactions: [LedgerTransaction],
        containing date: Date = .now,
        calendar: Calendar = .current
    ) -> PeriodSummary {
        summary(for: transactions, in: .month, of: date, calendar: calendar)
    }

    static func daySummary(
        for transactions: [LedgerTransaction],
        containing date: Date = .now,
        calendar: Calendar = .current
    ) -> PeriodSummary {
        summary(for: transactions, in: .day, of: date, calendar: calendar)
    }
}
