import Foundation
import Observation

enum TransactionFilter: String, CaseIterable, Identifiable {
    case all
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .expense: return "支出"
        case .income: return "收入"
        }
    }
}

struct DayGroup: Identifiable {
    let day: Date
    let items: [LedgerTransaction]
    let summary: PeriodSummary

    var id: Date { day }
}

@MainActor
@Observable
final class TransactionViewModel {
    var selectedMonth: Date
    var filter: TransactionFilter = .all

    init(date: Date = .now, calendar: Calendar = .current) {
        selectedMonth = Self.normalizedMonth(for: date, calendar: calendar)
    }

    func previousMonth(calendar: Calendar = .current) {
        if let date = calendar.date(byAdding: .month, value: -1, to: selectedMonth) {
            selectedMonth = Self.normalizedMonth(for: date, calendar: calendar)
        }
    }

    func nextMonth(calendar: Calendar = .current) {
        if let date = calendar.date(byAdding: .month, value: 1, to: selectedMonth) {
            selectedMonth = Self.normalizedMonth(for: date, calendar: calendar)
        }
    }

    var isCurrentMonth: Bool {
        Calendar.current.isDate(selectedMonth, equalTo: .now, toGranularity: .month)
    }

    func filteredTransactions(
        _ transactions: [LedgerTransaction],
        calendar: Calendar = .current
    ) -> [LedgerTransaction] {
        transactions.filter { transaction in
            guard calendar.isDate(transaction.transactionTime, equalTo: selectedMonth, toGranularity: .month) else {
                return false
            }
            switch filter {
            case .all: return true
            case .expense: return transaction.type == .expense
            case .income: return transaction.type == .income
            }
        }
    }

    func summary(
        _ transactions: [LedgerTransaction],
        calendar: Calendar = .current
    ) -> PeriodSummary {
        StatisticsService.summary(for: transactions, in: .month, of: selectedMonth, calendar: calendar)
    }

    func groups(
        _ transactions: [LedgerTransaction],
        calendar: Calendar = .current
    ) -> [DayGroup] {
        let filtered = filteredTransactions(transactions, calendar: calendar)
        let grouped = Dictionary(grouping: filtered) {
            calendar.startOfDay(for: $0.transactionTime)
        }

        return grouped.map { day, items in
            let sorted = items.sorted { $0.transactionTime > $1.transactionTime }
            let summary = sorted.reduce(into: PeriodSummary()) { result, transaction in
                switch transaction.type {
                case .income: result.income += transaction.amount
                case .expense: result.expense += transaction.amount
                }
            }
            return DayGroup(day: day, items: sorted, summary: summary)
        }
        .sorted { $0.day > $1.day }
    }

    static func normalizedMonth(for date: Date, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: components) ?? date
    }
}
