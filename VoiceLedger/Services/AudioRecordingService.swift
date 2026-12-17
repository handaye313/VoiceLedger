import AVFoundation
import Foundation
import Observation

enum RecordingError: LocalizedError {
    case inputUnavailable

    var errorDescription: String? {
        switch self {
        case .inputUnavailable:
            return "没有可用的麦克风输入，请在真机上重试"
        }
    }
}

/// 录音与实时音量采集。录音数据的消费方通过 onBuffer 注入。
/// 不加 MainActor：音频 tap 在音频线程回调，音量通过主线程任务写回。
@Observable
final class AudioRecordingService {
    /// 最近采集到的音量（0...1），按时间从旧到新排列。
    private(set) var levels: [CGFloat] = []
    private(set) var isRecording = false

    /// 音频回调发生在音频线程，回调内只做写入，不访问主线程状态。
    @ObservationIgnored var onBuffer: ((AVAudioPCMBuffer) -> Void)?

    private let engine = AVAudioEngine()
    private let maxLevelCount = 40
    /// 平滑后的音量，用于避免波形抖动。
    private var smoothedLevel: CGFloat = 0

    static var isAuthorized: Bool {
        AVAudioApplication.shared.recordPermission == .granted
    }

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func start() throws {
        guard !isRecording else { return }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // 模拟器或没有可用输入设备时采样率为 0，安装 tap 会崩溃。
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw RecordingError.inputUnavailable
        }

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            self.onBuffer?(buffer)
            let level = Self.normalizedLevel(of: buffer)
            Task { @MainActor [weak self] in
                self?.append(level: level)
            }
        }

        engine.prepare()
        try engine.start()
        levels = []
        smoothedLevel = 0
        isRecording = true
    }

    func stop() {
        guard isRecording else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        // 复用同一个 AVAudioEngine 时，停止后必须 reset，否则下一次 start
        // 输入节点不会重新投递音频缓冲，第二次识别收不到声音而失败（重启 App 才恢复）。
        engine.reset()
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func append(level: CGFloat) {
        // 起音快、回落慢，更接近真实音量表的手感。
        let factor: CGFloat = level > smoothedLevel ? 0.65 : 0.22
        smoothedLevel += (level - smoothedLevel) * factor
        // 极低音量直接视为静音，避免底噪把波形撑起来。
        let display = smoothedLevel < 0.06 ? 0 : smoothedLevel

        levels.append(display)
        if levels.count > maxLevelCount {
            levels.removeFirst(levels.count - maxLevelCount)
        }
    }

    /// 将音频缓冲换算为 0...1 的音量。语音通常落在 -55dB 到 -10dB 区间。
    nonisolated static func normalizedLevel(of buffer: AVAudioPCMBuffer) -> CGFloat {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }

        var sum: Float = 0
        for index in 0..<frameCount {
            let sample = channel[index]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameCount))
        return normalizedLevel(rms: rms)
    }

    /// 分贝归一化：-55dB 以下为 0，-10dB 以上为 1。
    nonisolated static func normalizedLevel(rms: Float) -> CGFloat {
        guard rms > 0 else { return 0 }
        let decibels = 20 * log10(rms)
        let minDecibels: Float = -55
        let maxDecibels: Float = -10
        let clamped = min(maxDecibels, max(minDecibels, decibels))
        return CGFloat((clamped - minDecibels) / (maxDecibels - minDecibels))
    }
}
