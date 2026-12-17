import XCTest
@testable import VoiceLedger

final class SummaryContextBuilderTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        calendar.firstWeekday = 2 // 周一为一周起点
        return calendar
    }

    /// 2026-12-02 是周三，属于 11-30 开始的那一周。
    private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func makeTransaction(
        type: TransactionType,
        amount: Decimal,
        category: String,
        time: Date,
        remark: String? = nil
    ) -> LedgerTransaction {
        LedgerTransaction(
            type: type,
            amount: amount,
            categoryID: UUID(),
            categoryName: category,
            transactionTime: time,
            remark: remark
        )
    }

    func testBuildIncludesPeriodTotalsAndCategories() {
        let now = date(12, 4, 12, 0)
        let transactions = [
            makeTransaction(type: .expense, amount: 35, category: "餐饮", time: date(12, 4, 12, 0), remark: "午餐"),
            makeTransaction(type: .expense, amount: 65, category: "餐饮", time: date(12, 2, 19, 0)),
            makeTransaction(type: .expense, amount: 100, category: "交通", time: date(12, 3, 8, 30)),
            makeTransaction(type: .income, amount: 5000, category: "工资", time: date(12, 1, 10, 0)),
            // 上月账单，不应计入本月/本周汇总
            makeTransaction(type: .expense, amount: 999, category: "购物", time: date(11, 20, 10, 0))
        ]

        let context = SummaryContextBuilder.build(transactions: transactions, now: now, calendar: calendar)

        // 本月：收入 5000，支出 200（上月的 999 不计入）
        XCTAssertTrue(context.contains("收入 ¥5,000.00"))
        XCTAssertTrue(context.contains("支出 ¥200.00"))
        // 本周支出分类，按金额降序并带占比
        XCTAssertTrue(context.contains("- 餐饮：¥100.00（占比 50%）"))
        XCTAssertTrue(context.contains("- 交通：¥100.00（占比 50%）"))
        // 最近账单包含明细行
        XCTAssertTrue(context.contains("12-4 12:00 支出 餐饮 -¥35.00 备注：午餐"))
        // 上月账单不进入本月/本周分类汇总（最近账单列表不限周期，可以出现）
        XCTAssertFalse(context.contains("- 购物：¥999.00"))
    }

    func testBuildWithEmptyTransactions() {
        let now = date(12, 4, 12, 0)
        let context = SummaryContextBuilder.build(transactions: [], now: now, calendar: calendar)

        XCTAssertTrue(context.contains("收入 ¥0.00"))
        XCTAssertTrue(context.contains("暂无支出"))
        XCTAssertTrue(context.contains("暂无账单"))
    }

    func testCategoryBreakdownSortedByAmount() {
        let now = date(12, 4, 12, 0)
        let transactions = [
            makeTransaction(type: .expense, amount: 20, category: "交通", time: date(12, 2, 8, 0)),
            makeTransaction(type: .expense, amount: 80, category: "餐饮", time: date(12, 3, 12, 0)),
            makeTransaction(type: .income, amount: 100, category: "工资", time: date(12, 3, 12, 0))
        ]

        let breakdown = SummaryContextBuilder.categoryBreakdown(
            transactions: transactions,
            in: .weekOfYear,
            of: now,
            calendar: calendar
        )

        XCTAssertEqual(breakdown.map(\.name), ["餐饮", "交通"])
        XCTAssertEqual(breakdown.map(\.amount), [80, 20])
    }
}
