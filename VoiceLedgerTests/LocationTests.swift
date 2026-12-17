import XCTest
import SwiftData
@testable import VoiceLedger

final class CoordinateTests: XCTestCase {
    func testDisplayTextUsesSixDecimals() {
        let coordinate = Coordinate(latitude: 31.230416, longitude: 121.473701)
        XCTAssertEqual(coordinate.displayText, "31.230416, 121.473701")
    }

    func testNegativeCoordinateFormatting() {
        let coordinate = Coordinate(latitude: -33.86882, longitude: -70.669265)
        XCTAssertEqual(coordinate.displayText, "-33.868820, -70.669265")
    }
}

@MainActor
final class TransactionCoordinateTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = ModelContext(container)
        SeedService.seedIfNeeded(in: context)
        return context
    }

    private func draft() -> TransactionDraft {
        TransactionDraft(
            type: .expense,
            amount: 35,
            categoryName: "餐饮",
            transactionTime: .now
        )
    }

    func testSaveStoresCoordinateOnEveryInsertedTransaction() throws {
        let context = try makeContext()
        let categories = try context.fetch(FetchDescriptor<VoiceLedger.Category>())
        let coordinate = Coordinate(latitude: 39.9042, longitude: 116.4074)

        let drafts = [
            draft(),
            TransactionDraft(type: .expense, amount: 12, categoryName: "交通", transactionTime: .now)
        ]

        let saved = try TransactionService.save(
            drafts: drafts,
            categories: categories,
            in: context,
            inputType: .voice,
            originalText: "测试语音",
            coordinate: coordinate
        )

        XCTAssertEqual(saved.count, 2)
        for transaction in saved {
            XCTAssertEqual(transaction.latitude, 39.9042)
            XCTAssertEqual(transaction.longitude, 116.4074)
            XCTAssertEqual(transaction.coordinate, coordinate)
        }
    }

    func testSaveWithoutCoordinateLeavesFieldsEmpty() throws {
        let context = try makeContext()
        let categories = try context.fetch(FetchDescriptor<VoiceLedger.Category>())

        let saved = try TransactionService.save(
            drafts: [draft()],
            categories: categories,
            in: context,
            inputType: .voice,
            originalText: nil
        )

        XCTAssertNil(saved.first?.latitude)
        XCTAssertNil(saved.first?.longitude)
        XCTAssertNil(saved.first?.coordinate)
    }

    func testTransactionCoordinatesSurviveRefetch() throws {
        let context = try makeContext()
        let categories = try context.fetch(FetchDescriptor<VoiceLedger.Category>())
        let coordinate = Coordinate(latitude: 22.5431, longitude: 114.0579)

        _ = try TransactionService.save(
            drafts: [draft()],
            categories: categories,
            in: context,
            inputType: .voice,
            originalText: nil,
            coordinate: coordinate
        )

        let fetched = try context.fetch(FetchDescriptor<LedgerTransaction>())
        XCTAssertEqual(fetched.first?.coordinate, coordinate)
    }
}
