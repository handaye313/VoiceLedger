import XCTest
@testable import VoiceLedger

final class AIValidatorTests: XCTestCase {
    private let categories: [CategoryOption] = [
        CategoryOption(name: "餐饮", type: .expense),
        CategoryOption(name: "交通", type: .expense),
        CategoryOption(name: "其他", type: .expense),
        CategoryOption(name: "工资", type: .income),
        CategoryOption(name: "其他", type: .income)
    ]

    private func decode(_ json: String) throws -> AIParseResult {
        try JSONDecoder().decode(AIParseResult.self, from: Data(json.utf8))
    }

    func testValidSingleTransactionNeedsNoConfirmation() throws {
        let result = try decode("""
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [{
            "type": "expense",
            "amount": 35.0,
            "category": "餐饮",
            "transactionTime": "2026-12-04T12:30:00",
            "paymentMethod": "微信",
            "merchant": null,
            "remark": "午餐",
            "confidence": 0.95
          }]
        }
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertFalse(outcome.needConfirm)
        XCTAssertEqual(outcome.drafts.count, 1)
        XCTAssertEqual(outcome.drafts[0].type, .expense)
        XCTAssertEqual(outcome.drafts[0].amount, Decimal(35))
        XCTAssertEqual(outcome.drafts[0].categoryName, "餐饮")
    }

    func testMissingAmountRequiresConfirmation() throws {
        let result = try decode("""
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [{
            "type": "expense",
            "amount": null,
            "category": "餐饮",
            "transactionTime": null,
            "paymentMethod": null,
            "merchant": null,
            "remark": "午餐",
            "confidence": 0.4
          }]
        }
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertTrue(outcome.needConfirm)
        XCTAssertEqual(outcome.drafts.count, 1)
        XCTAssertEqual(outcome.drafts[0].amount, 0)
        XCTAssertNotNil(outcome.drafts[0].transactionTime)
    }

    func testUnknownCategoryFallsBackToOther() throws {
        let result = try decode("""
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [{
            "type": "expense",
            "amount": 12.0,
            "category": "宠物",
            "transactionTime": "2026-12-04T08:00:00"
          }]
        }
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertEqual(outcome.drafts[0].categoryName, "其他")
        XCTAssertFalse(outcome.needConfirm)
    }

    func testMultipleTransactionsProduceMultipleDrafts() throws {
        let result = try decode("""
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [
            {"type": "expense", "amount": 12.0, "category": "餐饮", "transactionTime": "2026-12-04T08:00:00"},
            {"type": "expense", "amount": 35.0, "category": "餐饮", "transactionTime": "2026-12-04T12:00:00"},
            {"type": "expense", "amount": 28.0, "category": "交通", "transactionTime": "2026-12-04T20:00:00"}
          ]
        }
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertEqual(outcome.drafts.count, 3)
        XCTAssertFalse(outcome.needConfirm)
        XCTAssertEqual(outcome.drafts.reduce(Decimal(0)) { $0 + $1.amount }, Decimal(75))
    }

    func testFailedResultProducesNoDrafts() throws {
        let result = try decode("""
        {"success": false, "needConfirm": false, "message": "没有识别到有效的记账信息", "transactions": []}
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertTrue(outcome.drafts.isEmpty)
        XCTAssertFalse(outcome.needConfirm)
    }

    func testChineseTypeIsAccepted() throws {
        let result = try decode("""
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [{"type": "收入", "amount": 500, "category": "工资"}]
        }
        """)

        let outcome = AIValidator.outcome(from: result, categories: categories)

        XCTAssertEqual(outcome.drafts[0].type, .income)
        XCTAssertEqual(outcome.drafts[0].categoryName, "工资")
    }
}
