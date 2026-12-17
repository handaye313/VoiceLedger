import XCTest
@testable import VoiceLedger

@MainActor
final class HomeViewModelErrorTests: XCTestCase {
    func testConsumeErrorReturnsMessageOnlyOnce() {
        let viewModel = HomeViewModel()
        viewModel.errorMessage = "AI 请求超时，请稍后重试"

        XCTAssertEqual(viewModel.consumeError(), "AI 请求超时，请稍后重试")
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNil(viewModel.consumeError())
    }

    func testConsumeErrorWhenEmpty() {
        let viewModel = HomeViewModel()
        XCTAssertNil(viewModel.consumeError())
    }
}
