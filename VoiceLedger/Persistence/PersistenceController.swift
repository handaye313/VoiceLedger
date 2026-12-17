import Foundation
import SwiftData

enum PersistenceController {
    static let schema = Schema([
        LedgerTransaction.self,
        Category.self,
        AIConfig.self
    ])

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
