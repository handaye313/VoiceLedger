import AVFoundation
import Foundation
import Observation
import Speech

enum SpeechError: LocalizedError {
    case unavailable
    case notAuthorized
    case noSpeech
    case timedOut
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

/// 音频缓冲区线程安全入口，供音频线程写入、主线程替换请求。
final class SpeechBufferSink: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func setRequest(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock()
        self.request = request
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        request?.append(buffer)
        lock.unlock()
    }
}

/// 基于 Apple Speech Framework 的中文实时语音识别。
@MainActor
@Observable
final class SpeechRecognitionService {
    private(set) var transcript = ""
    private(set) var isRecognizing = false

    let sink = SpeechBufferSink()

    private var recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    private var currentRequest: SFSpeechAudioBufferRecognitionRequest?
    private var finalContinuation: CheckedContinuation<String, Error>?
    private var finalResult: Result<String, Error>?
    private var didComplete = false
    private var recognitionError: Error?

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

    func start() throws {
        guard Self.isAuthorized else { throw SpeechError.notAuthorized }
        cancel()

        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")) ?? SFSpeechRecognizer()
        guard let recognizer, recognizer.isAvailable else { throw SpeechError.unavailable }
        self.recognizer = recognizer

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.taskHint = .dictation
        currentRequest = request
        sink.setRequest(request)

        transcript = ""
        finalResult = nil
        recognitionError = nil
        didComplete = false
        isRecognizing = true

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.complete(with: .success(self.transcript))
                    }
                }
                if let error {
                    let localized = SpeechError.localized(error)
                    self.recognitionError = localized
                    if self.transcript.isEmpty {
                        self.complete(with: .failure(localized))
                    }
                }
            }
        }
    }

    /// 结束录音后等待最终识别结果。
    func finish() async throws -> String {
        currentRequest?.endAudio()
        sink.setRequest(nil)

        if let finalResult {
            return try finalResult.get()
        }

        return try await withCheckedThrowingContinuation { continuation in
            finalContinuation = continuation
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard let self else { return }
                self.handleTimeout()
            }
        }
    }

    func cancel() {
        sink.setRequest(nil)
        currentRequest?.endAudio()
        currentRequest = nil
        task?.cancel()
        task = nil
        isRecognizing = false
        if !didComplete {
            didComplete = true
            if let continuation = finalContinuation {
                finalContinuation = nil
                continuation.resume(throwing: SpeechError.noSpeech)
            }
        }
    }

    private func handleTimeout() {
        guard !didComplete else { return }
        if !transcript.isEmpty {
            complete(with: .success(transcript))
        } else {
            complete(with: .failure(recognitionError ?? SpeechError.timedOut))
        }
    }

    private func complete(with result: Result<String, Error>) {
        guard !didComplete else { return }
        didComplete = true
        finalResult = result
        isRecognizing = false
        currentRequest = nil
        sink.setRequest(nil)
        task = nil

        if let continuation = finalContinuation {
            finalContinuation = nil
            continuation.resume(with: result)
        }
    }
}
