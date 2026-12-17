import XCTest
@testable import VoiceLedger

final class AudioLevelTests: XCTestCase {
    func testSilenceIsZero() {
        XCTAssertEqual(AudioRecordingService.normalizedLevel(rms: 0), 0)
    }

    func testVeryQuietSoundIsZero() {
        // -60dB 低于下限 -55dB，应被归一化为 0。
        let rms = Float(pow(10.0, -60.0 / 20.0))
        XCTAssertEqual(AudioRecordingService.normalizedLevel(rms: rms), 0, accuracy: 0.0001)
    }

    func testNormalSpeechFallsInMiddleRange() {
        // 正常说话约 -30dB，应落在中间区间，而不是直接顶到满值。
        let rms = Float(pow(10.0, -30.0 / 20.0))
        let level = AudioRecordingService.normalizedLevel(rms: rms)

        XCTAssertGreaterThan(level, 0.4)
        XCTAssertLessThan(level, 0.7)
    }

    func testLoudSoundSaturatesAtOne() {
        // -6dB 高于上限 -10dB，应封顶为 1。
        let rms = Float(pow(10.0, -6.0 / 20.0))
        XCTAssertEqual(AudioRecordingService.normalizedLevel(rms: rms), 1)
    }

    func testQuieterSoundProducesSmallerLevel() {
        let quiet = AudioRecordingService.normalizedLevel(rms: Float(pow(10.0, -45.0 / 20.0)))
        let loud = AudioRecordingService.normalizedLevel(rms: Float(pow(10.0, -20.0 / 20.0)))

        XCTAssertGreaterThan(loud, quiet)
    }
}
