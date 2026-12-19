import Foundation
import Observation
import SwiftData
import SwiftUI

/// AI 汇总页：按住说话提问，AI 依据本地账单统计数据用自然语言回答。
@MainActor
@Observable
final class AISummaryViewModel {
    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
        case asking
    }

    struct Message: Identifiable, Equatable {
        enum Role: Equatable { case question, answer }
        let id = UUID()
        let role: Role
        var text: String
    }

    var phase: Phase = .idle
    var messages: [Message] = []
    var errorMessage: String?
    var showPermissionAlert = false

    let audio = AudioRecordingService()
    let speech = SpeechRecognitionService()

    private let aiService = AIParsingService()
    private var modelContext: ModelContext?
    private var recordStart: Date?
    private var autoStopTask: Task<Void, Never>?

    /// 进入页面时申请麦克风与语音识别权限。
    func preparePermissions() {
        Task {
            _ = await AudioRecordingService.requestPermission()
            _ = await SpeechRecognitionService.requestPermission()
            // 中文识别模型首次需要下载，提前在后台准备好。
            await SpeechRecognitionService.prepareModel()
        }
    }

    func startRecording(context: ModelContext) {
        guard phase == .idle else { return }
        guard AudioRecordingService.isAuthorized, SpeechRecognitionService.isAuthorized else {
            showPermissionAlert = true
            preparePermissions()
            return
        }

        modelContext = context

        do {
            try speech.start()
            audio.onBuffer = { [sink = speech.sink] buffer in
                sink.append(buffer)
            }
            try audio.start()
            recordStart = .now
            withAnimation(.easeOut(duration: 0.2)) {
                phase = .recording
            }
            scheduleAutoStop()
        } catch {
            audio.stop()
            speech.cancel()
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    func finishRecording() {
        guard phase == .recording else { return }
        autoStopTask?.cancel()
        autoStopTask = nil

        let duration = recordStart.map { Date.now.timeIntervalSince($0) } ?? 0
        recordStart = nil
        audio.stop()

        guard duration >= 1.0 else {
            speech.cancel()
            phase = .idle
            errorMessage = "录音时间太短，请按住按钮把问题说完再松开"
            return
        }

        phase = .transcribing
        Task {
            await processRecording()
        }
    }

    /// 取出并清空错误信息，视图层消费一次就关闭弹窗，避免重复弹出。
    func consumeError() -> String? {
        guard let message = errorMessage else { return nil }
        errorMessage = nil
        return message
    }

    // MARK: - Private

    private func scheduleAutoStop() {
        autoStopTask?.cancel()
        autoStopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.phase == .recording {
                self.finishRecording()
            }
        }
    }

    private func processRecording() async {
        var question: Message?
        do {
            let text = try await speech.finish()
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw SpeechError.noSpeech }

            // 提问先上屏，等待 AI 回答期间用户能看到自己问了什么。
            let asked = Message(role: .question, text: trimmed)
            question = asked
            withAnimation(.easeOut(duration: 0.2)) {
                messages.append(asked)
                phase = .asking
            }

            let answer = try await requestAnswer(question: trimmed)
            withAnimation(.easeOut(duration: 0.2)) {
                messages.append(Message(role: .answer, text: answer))
                phase = .idle
            }
        } catch {
            // 回答失败时撤回刚展示的提问，保证会话列表里不残留没有回答的问题。
            if let question, let index = messages.firstIndex(where: { $0.id == question.id }) {
                messages.remove(at: index)
            }
            phase = .idle
            errorMessage = SpeechError.localized(error).localizedDescription
        }
    }

    private func requestAnswer(question: String) async throws -> String {
        guard let context = modelContext else {
            throw AIError.invalidRequest("本地数据不可用")
        }
        let config = try AIConfigLoader.load(context: context)
        let transactions = try context.fetch(
            FetchDescriptor<LedgerTransaction>(
                sortBy: [SortDescriptor(\.transactionTime, order: .reverse)]
            )
        )
        let dataContext = SummaryContextBuilder.build(transactions: transactions)
        return try await aiService.ask(
            question: question,
            dataContext: dataContext,
            history: recentTurns(),
            config: config
        )
    }

    /// 取最近最多 3 轮已完成的问答作为多轮对话上下文（当前未回答的提问不会成对，自然被排除）。
    private func recentTurns() -> [(question: String, answer: String)] {
        var turns: [(question: String, answer: String)] = []
        var pendingQuestion: String?
        for message in messages {
            switch message.role {
            case .question:
                pendingQuestion = message.text
            case .answer:
                if let questionText = pendingQuestion {
                    turns.append((question: questionText, answer: message.text))
                    pendingQuestion = nil
                }
            }
        }
        return Array(turns.suffix(3))
    }
}
