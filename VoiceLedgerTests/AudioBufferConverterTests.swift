import AVFoundation
import XCTest
@testable import VoiceLedger

final class AudioBufferConverterTests: XCTestCase {
    private func sineBuffer(sampleRate: Double, frames: AVAudioFrameCount) -> AVAudioPCMBuffer {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        for index in 0..<Int(frames) {
            samples[index] = Float(sin(Double(index) * 2 * .pi * 440 / sampleRate)) * 0.5
        }
        return buffer
    }

    func testDownsamplesTo16kMonoInt16() throws {
        let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
        let output = try AudioBufferConverter().convert(sineBuffer(sampleRate: 48_000, frames: 4_800), to: target)

        XCTAssertEqual(output.format, target)
        // 48kHz 的 0.1 秒应得到约 1600 帧（允许转换器内部延迟带来的少量偏差）。
        XCTAssertEqual(Double(output.frameLength), 1_600, accuracy: 64)
    }

    func testSameFormatReturnsOriginalBuffer() throws {
        let buffer = sineBuffer(sampleRate: 16_000, frames: 160)
        let output = try AudioBufferConverter().convert(buffer, to: buffer.format)
        XCTAssertTrue(output === buffer)
    }

    func testNewErrorMessagesAreChinese() {
        XCTAssertEqual(SpeechError.localeUnsupported.localizedDescription, "当前设备不支持中文语音识别")
        XCTAssertEqual(SpeechError.modelDownloading.localizedDescription, "正在下载中文语音识别模型，请稍后再试")
    }
}
