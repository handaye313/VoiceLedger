import AVFoundation
import Foundation
import Observation
import Speech

enum SpeechError: LocalizedError {
    case unavailable
    case notAuthorized
    case noSpeech
    case timedOut
    /// 设备或系统不支持中文语音识别。
    case localeUnsupported
    /// 中文语音识别模型尚未下载完成。
    case modelDownloading
    /// 其他系统错误，附带已翻译的中文说明。
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "当前语音识别服务不可用，请稍后重试"
        case .notAuthorized:
            return "未获得语音识别权限，请前往系统设置授权"
        case .noSpeech:
            return "没有识别到语音内容，请靠近麦克风重新说一遍"
        case .timedOut:
            return "语音识别超时，请重试"
        case .localeUnsupported:
            return "当前设备不支持中文语音识别"
        case .modelDownloading:
            return "正在下载中文语音识别模型，请稍后再试"
        case .failed(let message):
            return message
        }
    }

    /// 把系统返回的英文错误转换为中文提示，避免界面直接显示 no speech detected 之类的原文。
    static func localized(_ error: Error) -> Error {
        if let speechError = error as? SpeechError {
            return speechError
        }

        let nsError = error as NSError
        let raw = error.localizedDescription
        let lowercased = raw.lowercased()

        if lowercased.contains("no speech") || lowercased.contains("no utterance") {
            return SpeechError.noSpeech
        }
        if lowercased.contains("not available") || lowercased.contains("unavailable") {
            return SpeechError.unavailable
        }
        if lowercased.contains("not authorized") || lowercased.contains("unauthorized") {
            return SpeechError.notAuthorized
        }
        if lowercased.contains("timed out") || lowercased.contains("timeout") {
            return SpeechError.timedOut
        }

        // kAFASRErrorDomain 是 Apple 语音识别服务的错误域。
        if nsError.domain == "kAFASRErrorDomain" {
            switch nsError.code {
            case 203, 1110:
                return SpeechError.noSpeech
            case 1101, 1102, 1107, 1700:
                return SpeechError.unavailable
            default:
                return SpeechError.failed("语音识别服务出错（\(nsError.code)），请重试")
            }
        }

        return SpeechError.failed("语音识别失败：\(raw)")
    }
}

/// 音频线程 → 识别管线的缓冲入口。
///
/// 音频 tap 在音频线程回调，这里只做加锁转发；缓冲会被复制一份，
/// 因为引擎可能在回调返回后复用原缓冲，而识别管线是异步消费的。
final class SpeechBufferSink: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: AsyncStream<AVAudioPCMBuffer>.Continuation?

    func connect(_ continuation: AsyncStream<AVAudioPCMBuffer>.Continuation) {
        lock.lock()
        let previous = self.continuation
        self.continuation = continuation
        lock.unlock()
        previous?.finish()
    }

    /// 断开并结束输入流，识别管线会把剩余音频处理完再收尾。
    func disconnect() {
        lock.lock()
        let previous = continuation
        continuation = nil
        lock.unlock()
        previous?.finish()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let continuation = continuation
        lock.unlock()
        guard let continuation, let copy = buffer.copy() as? AVAudioPCMBuffer else { return }
        continuation.yield(copy)
    }
}

/// 把麦克风原始格式转换为识别模型要求的格式（通常是 16kHz 单声道）。
final class AudioBufferConverter {
    private var converter: AVAudioConverter?

    func convert(_ buffer: AVAudioPCMBuffer, to format: AVAudioFormat) throws -> AVAudioPCMBuffer {
        if buffer.format == format { return buffer }

        if converter == nil
            || converter?.inputFormat != buffer.format
            || converter?.outputFormat != format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            // 流式转换不做首帧预填充，避免每段音频前插入静音。
            converter?.primeMethod = .none
        }
        guard let converter else { throw SpeechError.unavailable }

        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 1
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
            throw SpeechError.unavailable
        }

        var error: NSError?
        var consumed = false
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return buffer
        }

        if status == .error {
            throw error ?? SpeechError.unavailable
        }
        return output
    }
}

/// 基于 SpeechAnalyzer（iOS 26）的中文实时语音识别，全程在设备端完成。
///
/// 优先使用 `SpeechTranscriber`；设备不支持时退回同属 SpeechAnalyzer 的 `DictationTranscriber`。
/// 对外接口与旧版保持一致：`start()` 同步返回，录音缓冲经 `sink` 送入，
/// 模型准备期间到达的音频会在流里排队，不会丢失。
@MainActor
@Observable
final class SpeechRecognitionService {
    private(set) var transcript = ""
    private(set) var isRecognizing = false

    let sink = SpeechBufferSink()

    static let preferredLocale = Locale(identifier: "zh-CN")

    @ObservationIgnored private var pipeline: Task<Void, Never>?
    @ObservationIgnored private var analyzer: SpeechAnalyzer?
    @ObservationIgnored private var sessionID = UUID()
    @ObservationIgnored private var finalizedText = ""
    @ObservationIgnored private var volatileText = ""
    @ObservationIgnored private var finalContinuation: CheckedContinuation<String, Error>?
    @ObservationIgnored private var finalResult: Result<String, Error>?
    @ObservationIgnored private var didComplete = false

    // 沿用系统语音识别授权，保证与旧版一致的权限流程。
    static var isAuthorized: Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized
    }

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    /// 预先下载中文识别模型。首次进入录音页面时调用，避免第一次录音时才发现模型缺失。
    static func prepareModel() async {
        guard let engine = try? await Engine.make(locale: preferredLocale) else { return }
        let modules = [engine.module]
        guard await AssetInventory.status(forModules: modules) != .installed else { return }
        if let request = try? await AssetInventory.assetInstallationRequest(supporting: modules) {
            try? await request.downloadAndInstall()
        }
    }

    func start() throws {
        guard Self.isAuthorized else { throw SpeechError.notAuthorized }
        cancel()

        let id = UUID()
        sessionID = id
        transcript = ""
        finalizedText = ""
        volatileText = ""
        finalResult = nil
        didComplete = false
        isRecognizing = true

        let (audioStream, audioContinuation) = AsyncStream<AVAudioPCMBuffer>.makeStream(
            bufferingPolicy: .unbounded
        )
        sink.connect(audioContinuation)

        pipeline = Task { [weak self] in
            await self?.run(audioStream: audioStream, id: id)
        }
    }

    /// 结束录音后等待最终识别结果。
    func finish() async throws -> String {
        // 结束输入流：管线处理完剩余音频后会 finalize 并给出最终结果。
        sink.disconnect()

        if let finalResult {
            return try finalResult.get()
        }

        let id = sessionID
        return try await withCheckedThrowingContinuation { continuation in
            finalContinuation = continuation
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                self?.handleTimeout(id: id)
            }
        }
    }

    func cancel() {
        sink.disconnect()
        pipeline?.cancel()
        pipeline = nil
        if let analyzer {
            Task { await analyzer.cancelAndFinishNow() }
        }
        analyzer = nil
        sessionID = UUID()
        isRecognizing = false
        if !didComplete {
            didComplete = true
            if let continuation = finalContinuation {
                finalContinuation = nil
                continuation.resume(throwing: SpeechError.noSpeech)
            }
        }
    }

    // MARK: - Pipeline

    private func run(audioStream: AsyncStream<AVAudioPCMBuffer>, id: UUID) async {
        do {
            let engine = try await Engine.make(locale: Self.preferredLocale)
            let modules = [engine.module]

            switch await AssetInventory.status(forModules: modules) {
            case .installed:
                break
            case .unsupported:
                throw SpeechError.localeUnsupported
            default:
                // 模型未就绪：后台继续下载，本次录音提示稍后重试。
                Task.detached {
                    try? await AssetInventory.assetInstallationRequest(supporting: modules)?.downloadAndInstall()
                }
                throw SpeechError.modelDownloading
            }

            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else {
                throw SpeechError.unavailable
            }
            guard id == sessionID else { return }

            let analyzer = SpeechAnalyzer(modules: modules)
            self.analyzer = analyzer

            let (input, inputBuilder) = AsyncStream<AnalyzerInput>.makeStream()
            try await analyzer.start(inputSequence: input)

            let results = Task { [weak self] in
                try await self?.consumeResults(of: engine, id: id)
            }

            // 格式转换在后台执行，不占用主线程。
            await Self.pump(audioStream, to: inputBuilder, format: format)

            try await analyzer.finalizeAndFinishThroughEndOfInput()
            try await results.value

            complete(with: .success(finalizedText + volatileText), id: id)
        } catch is CancellationError {
            return
        } catch {
            complete(with: .failure(SpeechError.localized(error)), id: id)
        }
    }

    private nonisolated static func pump(
        _ audioStream: AsyncStream<AVAudioPCMBuffer>,
        to inputBuilder: AsyncStream<AnalyzerInput>.Continuation,
        format: AVAudioFormat
    ) async {
        let converter = AudioBufferConverter()
        for await buffer in audioStream {
            if let converted = try? converter.convert(buffer, to: format) {
                inputBuilder.yield(AnalyzerInput(buffer: converted))
            }
        }
        inputBuilder.finish()
    }

    private func consumeResults(of engine: Engine, id: UUID) async throws {
        switch engine {
        case .speech(let transcriber):
            for try await result in transcriber.results {
                apply(text: String(result.text.characters), isFinal: result.isFinal, id: id)
            }
        case .dictation(let transcriber):
            for try await result in transcriber.results {
                apply(text: String(result.text.characters), isFinal: result.isFinal, id: id)
            }
        }
    }

    /// 已定稿的结果追加保存，未定稿（volatile）的结果会被后续结果替换。
    private func apply(text: String, isFinal: Bool, id: UUID) {
        guard id == sessionID else { return }
        if isFinal {
            finalizedText += text
            volatileText = ""
        } else {
            volatileText = text
        }
        transcript = finalizedText + volatileText
    }

    private func handleTimeout(id: UUID) {
        guard id == sessionID, !didComplete else { return }
        if !transcript.isEmpty {
            complete(with: .success(transcript), id: id)
        } else {
            complete(with: .failure(SpeechError.timedOut), id: id)
        }
    }

    private func complete(with result: Result<String, Error>, id: UUID) {
        guard id == sessionID, !didComplete else { return }
        didComplete = true
        finalResult = result
        isRecognizing = false
        sink.disconnect()
        pipeline = nil

        if case .failure = result, let analyzer {
            Task { await analyzer.cancelAndFinishNow() }
        }
        analyzer = nil

        if let continuation = finalContinuation {
            finalContinuation = nil
            continuation.resume(with: result)
        }
    }
}

/// 实际使用的识别模块。
private enum Engine {
    case speech(SpeechTranscriber)
    case dictation(DictationTranscriber)

    var module: any SpeechModule {
        switch self {
        case .speech(let transcriber): return transcriber
        case .dictation(let transcriber): return transcriber
        }
    }

    static func make(locale: Locale) async throws -> Engine {
        if SpeechTranscriber.isAvailable,
           let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            return .speech(SpeechTranscriber(
                locale: supported,
                transcriptionOptions: [],
                reportingOptions: [.volatileResults],
                attributeOptions: []
            ))
        }

        if let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale) {
            return .dictation(DictationTranscriber(
                locale: supported,
                contentHints: [],
                transcriptionOptions: [.punctuation],
                reportingOptions: [.volatileResults],
                attributeOptions: []
            ))
        }

        throw SpeechError.localeUnsupported
    }
}
