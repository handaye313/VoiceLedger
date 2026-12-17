import XCTest
@testable import VoiceLedger

final class ModelListTests: XCTestCase {
    func testModelsEndpointFromBaseURLWithV1() throws {
        let url = try AIParsingService.modelsEndpoint(baseURL: "https://api.deepseek.com/v1")
        XCTAssertEqual(url.absoluteString, "https://api.deepseek.com/v1/models")
    }

    func testModelsEndpointFromBareHost() throws {
        let url = try AIParsingService.modelsEndpoint(baseURL: "https://api.openai.com")
        XCTAssertEqual(url.absoluteString, "https://api.openai.com/v1/models")
    }

    func testModelsEndpointFromChatCompletionsURL() throws {
        let url = try AIParsingService.modelsEndpoint(
            baseURL: "https://api.example.com/v1/chat/completions"
        )
        XCTAssertEqual(url.absoluteString, "https://api.example.com/v1/models")
    }

    func testModelsEndpointTrimsTrailingSlash() throws {
        let url = try AIParsingService.modelsEndpoint(baseURL: "https://api.example.com/v1/")
        XCTAssertEqual(url.absoluteString, "https://api.example.com/v1/models")
    }

    func testModelsEndpointRejectsInvalid() {
        XCTAssertThrowsError(try AIParsingService.modelsEndpoint(baseURL: ""))
        XCTAssertThrowsError(try AIParsingService.modelsEndpoint(baseURL: "not a url"))
    }

    func testParseModelsDeduplicatesAndSorts() throws {
        let json = """
        {
          "object": "list",
          "data": [
            {"id": "deepseek-reasoner", "object": "model"},
            {"id": "deepseek-chat", "object": "model"},
            {"id": "deepseek-chat", "object": "model"},
            {"id": "  deepseek-coder  ", "object": "model"},
            {"id": "", "object": "model"}
          ]
        }
        """

        let models = try AIParsingService.parseModels(from: Data(json.utf8))

        XCTAssertEqual(models, ["deepseek-chat", "deepseek-coder", "deepseek-reasoner"])
    }

    func testParseModelsThrowsWhenEmpty() {
        let json = """
        {"object": "list", "data": []}
        """

        XCTAssertThrowsError(try AIParsingService.parseModels(from: Data(json.utf8)))
    }

    func testParseModelsThrowsOnUnexpectedShape() {
        let json = """
        {"models": ["a", "b"]}
        """

        XCTAssertThrowsError(try AIParsingService.parseModels(from: Data(json.utf8)))
    }
}
