import XCTest
@testable import VoiceLedger

final class StatisticsServiceTests: XCTestCase {
    private func makeTransaction(
        type: TransactionType,
        amount: Decimal,
        date: Date
    ) -> LedgerTransaction {
        LedgerTransaction(
            type: type,
            amount: amount,
            categoryID: UUID(),
            categoryName: type == .expense ? "餐饮" : "工资",
            transactionTime: date
        )
    }

    func testMonthSummaryAggregatesIncomeAndExpense() {
        let now = Date()
        let transactions = [
            makeTransaction(type: .expense, amount: 35, date: now),
            makeTransaction(type: .expense, amount: 15, date: now),
            makeTransaction(type: .income, amount: 100, date: now),
            makeTransaction(
                type: .expense,
                amount: 999,
                date: Calendar.current.date(byAdding: .month, value: -2, to: now) ?? now
            )
        ]

        let summary = StatisticsService.monthSummary(for: transactions, containing: now)

        XCTAssertEqual(summary.expense, 50)
        XCTAssertEqual(summary.income, 100)
        XCTAssertEqual(summary.balance, 50)
    }

    func testDaySummaryExcludesOtherDays() {
        let now = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
        let transactions = [
            makeTransaction(type: .expense, amount: 20, date: now),
            makeTransaction(type: .expense, amount: 80, date: yesterday)
        ]

        let summary = StatisticsService.daySummary(for: transactions, containing: now)

        XCTAssertEqual(summary.expense, 20)
        XCTAssertEqual(summary.income, 0)
    }

    func testBalanceCanBeNegative() {
        let now = Date()
        let transactions = [
            makeTransaction(type: .expense, amount: 80, date: now),
            makeTransaction(type: .income, amount: 30, date: now)
        ]

        let summary = StatisticsService.monthSummary(for: transactions, containing: now)

        XCTAssertEqual(summary.balance, -50)
    }
}

final class AmountFormatterTests: XCTestCase {
    func testPlainNumberKeepsTwoDecimalsAndGrouping() {
        XCTAssertEqual(AmountFormatter.number(Decimal(35)), "35.00")
        XCTAssertEqual(AmountFormatter.number(Decimal(string: "3286.5") ?? 0), "3,286.50")
    }

    func testCurrencyAndSignedDisplay() {
        XCTAssertEqual(AmountFormatter.currency(Decimal(35)), "¥35.00")
        XCTAssertEqual(AmountFormatter.currency(Decimal(-35)), "-¥35.00")
        XCTAssertEqual(AmountFormatter.signed(Decimal(35), type: .expense), "-¥35.00")
        XCTAssertEqual(AmountFormatter.signed(Decimal(35), type: .income), "+¥35.00")
    }

    func testEditingStringAndParsing() {
        XCTAssertEqual(AmountFormatter.editingString(Decimal(string: "35.50") ?? 0), "35.5")
        XCTAssertEqual(AmountFormatter.parse("1,234.50"), Decimal(string: "1234.5"))
        XCTAssertNil(AmountFormatter.parse(""))
        XCTAssertNil(AmountFormatter.parse("abc"))
    }
}

@MainActor
final class TransactionFilterTests: XCTestCase {
    func testFilteringByTypeAndMonth() {
        let viewModel = TransactionViewModel()
        let now = Date()
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now

        let transactions = [
            LedgerTransaction(type: .expense, amount: 10, categoryID: UUID(), categoryName: "餐饮", transactionTime: now),
            LedgerTransaction(type: .income, amount: 20, categoryID: UUID(), categoryName: "工资", transactionTime: now),
            LedgerTransaction(type: .expense, amount: 30, categoryID: UUID(), categoryName: "餐饮", transactionTime: lastMonth)
        ]

        viewModel.filter = .expense
        let expenses = viewModel.filteredTransactions(transactions)
        XCTAssertEqual(expenses.count, 1)
        XCTAssertEqual(expenses.first?.amount, Decimal(10))

        viewModel.filter = .all
        let all = viewModel.filteredTransactions(transactions)
        XCTAssertEqual(all.count, 2)
    }
}
