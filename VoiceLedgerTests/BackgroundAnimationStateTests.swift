import XCTest
@testable import VoiceLedger

@MainActor
final class BackgroundAnimationStateTests: XCTestCase {
    func testElapsedFreezesWhilePausedAndContinuesAfterResume() {
        let state = BackgroundAnimationState()
        let start = Date(timeIntervalSince1970: 1_000)

        state.setPaused(false, now: start)
        XCTAssertEqual(state.elapsed(at: start.addingTimeInterval(3)), 3, accuracy: 0.001)

        state.setPaused(true, now: start.addingTimeInterval(3))
        XCTAssertEqual(state.elapsed(at: start.addingTimeInterval(10)), 3, accuracy: 0.001)

        state.setPaused(false, now: start.addingTimeInterval(10))
        XCTAssertEqual(state.elapsed(at: start.addingTimeInterval(12)), 5, accuracy: 0.001)
    }

    func testNestedSuspensionsRequireMatchingResumes() {
        let state = BackgroundAnimationState()
        state.suspend()
        state.suspend()
        XCTAssertTrue(state.isSuspended)
        state.resume()
        XCTAssertTrue(state.isSuspended)
        state.resume()
        XCTAssertFalse(state.isSuspended)
        state.resume()
        XCTAssertEqual(state.suspensionCount, 0)
    }

    func testProgressStartsAtZeroAndPeaksAtDuration() {
        XCTAssertEqual(GlassBackground.progress(time: 0, duration: 10, delay: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(GlassBackground.progress(time: 0.5, duration: 10, delay: 0.9), 0, accuracy: 0.0001)
        XCTAssertEqual(GlassBackground.progress(time: 10, duration: 10, delay: 0), 1, accuracy: 0.0001)
        XCTAssertEqual(GlassBackground.progress(time: 20, duration: 10, delay: 0), 0, accuracy: 0.0001)
    }
}
