import XCTest
@testable import VoiceLedger

final class AIResponseDecodingTests: XCTestCase {
    func testDecodesPRDSample() throws {
        let json = """
        {
          "success": true,
          "needConfirm": false,
          "message": "解析成功",
          "transactions": [
            {
              "type": "expense",
              "amount": 268.00,
              "category": "餐饮",
              "transactionTime": "2026-12-02T19:00:00",
              "paymentMethod": "微信",
              "merchant": "火锅",
              "remark": "和朋友吃火锅",
              "confidence": 0.96
            }
          ]
        }
        """

        let result = try JSONDecoder().decode(AIParseResult.self, from: Data(json.utf8))

        XCTAssertTrue(result.success)
        XCTAssertFalse(result.needConfirm)
        XCTAssertEqual(result.message, "解析成功")
        XCTAssertEqual(result.transactions.count, 1)

        let transaction = try XCTUnwrap(result.transactions.first)
        XCTAssertEqual(transaction.type, "expense")
        XCTAssertEqual(transaction.amount, Decimal(268))
        XCTAssertEqual(transaction.category, "餐饮")
        XCTAssertNotNil(transaction.transactionTime)
        XCTAssertEqual(transaction.paymentMethod, "微信")
        XCTAssertEqual(transaction.merchant, "火锅")
        XCTAssertEqual(transaction.remark, "和朋友吃火锅")
        XCTAssertEqual(transaction.confidence ?? 0, 0.96, accuracy: 0.0001)
    }

    func testDecodesStringAmountAndNullFields() throws {
        let json = """
        {
          "success": true,
          "needConfirm": true,
          "message": "金额不明确",
          "transactions": [
            {
              "type": "expense",
              "amount": "35.50",
              "category": null,
              "transactionTime": null,
              "paymentMethod": null,
              "merchant": null,
              "remark": null,
              "confidence": null
            }
          ]
        }
        """

        let result = try JSONDecoder().decode(AIParseResult.self, from: Data(json.utf8))
        let transaction = try XCTUnwrap(result.transactions.first)

        XCTAssertTrue(result.needConfirm)
        XCTAssertEqual(transaction.amount, Decimal(string: "35.5"))
        XCTAssertNil(transaction.category)
        XCTAssertNil(transaction.transactionTime)
    }

    func testDecodesNonLedgerStatement() throws {
        let json = """
        {
          "success": false,
          "needConfirm": false,
          "message": "没有识别到有效的记账信息",
          "transactions": []
        }
        """

        let result = try JSONDecoder().decode(AIParseResult.self, from: Data(json.utf8))

        XCTAssertFalse(result.success)
        XCTAssertTrue(result.transactions.isEmpty)
        XCTAssertEqual(result.message, "没有识别到有效的记账信息")
    }

    func testExtractsJSONFromMarkdownFence() {
        let content = """
        ```json
        {"success":true,"needConfirm":false,"message":"ok","transactions":[]}
        ```
        """

        let json = AIParsingService.extractJSON(from: content)
        XCTAssertEqual(json, #"{"success":true,"needConfirm":false,"message":"ok","transactions":[]}"#)
    }

    func testDateParsingSupportsLocalAndISOFormats() {
        XCTAssertNotNil(DateParsing.parse("2026-12-02T19:00:00"))
        XCTAssertNotNil(DateParsing.parse("2026-12-02 19:00:00"))
        XCTAssertNotNil(DateParsing.parse("2026-12-02T19:00:00Z"))
        XCTAssertNil(DateParsing.parse("不是日期"))
    }
}
