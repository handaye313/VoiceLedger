import Foundation
import Observation
import SwiftData
import SwiftUI

struct RecordSuccess: Identifiable {
    let id = UUID()
    let title: String
    let amount: String
    let detail: String
    let isIncome: Bool
}

/// 首页语音记账流程：录音 → 识别 → AI 解析 → 校验 → 本地保存 → 反馈。
@MainActor
@Observable
final class HomeViewModel {
    enum Phase: Equatable {
        case idle
        case recording
        case transcribing
        case parsing
    }

    var phase: Phase = .idle
    var errorMessage: String?
    var showPermissionAlert = false
    var confirmationDrafts: [TransactionDraft] = []
    var isShowingConfirmation = false
    var successInfo: RecordSuccess?

    let audio = AudioRecordingService()
    let speech = SpeechRecognitionService()

    private let aiService = AIParsingService()
    private let locationService = LocationService()
    private var modelContext: ModelContext?
    private var categories: [Category] = []
    private var recordStart: Date?
    private var pendingOriginalText: String?
    private var lastInserted: [LedgerTransaction] = []
    private var autoStopTask: Task<Void, Never>?
    private var dismissSuccessTask: Task<Void, Never>?
    /// 本次录音期间采集到的位置，用于保存到所有生成的账单。
    private var recordingCoordinate: Coordinate?
    private var locationTask: Task<Coordinate?, Never>?

    /// 首次进入首页时申请麦克风、语音识别与定位权限。
    func preparePermissions() {
        Task {
            _ = await AudioRecordingService.requestPermission()
            _ = await SpeechRecognitionService.requestPermission()
            locationService.requestAuthorizationIfNeeded()
            // 中文识别模型首次需要下载，提前在后台准备好。
            await SpeechRecognitionService.prepareModel()
        }
    }

    func startRecording(context: ModelContext, categories: [Category]) {
        guard phase == .idle else { return }
        guard AudioRecordingService.isAuthorized, SpeechRecognitionService.isAuthorized else {
            showPermissionAlert = true
            preparePermissions()
            return
        }

        modelContext = context
        self.categories = categories
        // 录音开始就并行采集位置，等保存时通常已经拿到结果。
        recordingCoordinate = nil
        locationTask = Task { [weak self] in
            guard let self else { return nil }
            return await self.locationService.requestCoordinate(timeout: 5)
        }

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
            errorMessage = "录音时间太短，请按住按钮说完一笔账再松开"
            return
        }

        phase = .transcribing
        Task {
            await processRecording()
        }
    }

    func confirmDrafts(_ drafts: [TransactionDraft]) {
        isShowingConfirmation = false
        confirmationDrafts = []
        save(drafts: drafts, originalText: pendingOriginalText)
        pendingOriginalText = nil
    }

    func cancelConfirmation() {
        isShowingConfirmation = false
        confirmationDrafts = []
        pendingOriginalText = nil
    }

    func undoLast() {
        guard let context = modelContext else { return }
        TransactionService.delete(lastInserted, in: context)
        lastInserted = []
        successInfo = nil
    }

    func dismissSuccess() {
        dismissSuccessTask?.cancel()
        successInfo = nil
    }

    /// 取出并清空错误信息。视图层消费一次就关闭弹窗，避免重复弹出。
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
        do {
            let text = try await speech.finish()
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw SpeechError.noSpeech }

            phase = .parsing
            let config = try loadConfig()
            let options = categories.map { CategoryOption(name: $0.name, type: $0.type) }
            let result = try await aiService.parse(
                text: trimmed,
                categories: options,
                now: .now,
                config: config
            )
            let outcome = AIValidator.outcome(from: result, categories: options)

            // 保存前等待定位结果，避免先保存后定位导致坐标丢失。
            if let task = locationTask {
                recordingCoordinate = await task.value ?? recordingCoordinate
            }

            handle(result: result, outcome: outcome, originalText: trimmed)
        } catch {
            phase = .idle
            errorMessage = SpeechError.localized(error).localizedDescription
        }
    }

    private func handle(
        result: AIParseResult,
        outcome: AIValidator.Outcome,
        originalText: String
    ) {
        guard result.success, !outcome.drafts.isEmpty else {
            phase = .idle
            errorMessage = result.message.isEmpty ? "没有识别到有效的记账信息" : result.message
            return
        }

        if outcome.needConfirm {
            phase = .idle
            pendingOriginalText = originalText
            confirmationDrafts = outcome.drafts
            isShowingConfirmation = true
            return
        }

        save(drafts: outcome.drafts, originalText: originalText)
    }

    private func save(drafts: [TransactionDraft], originalText: String?) {
        guard let context = modelContext else {
            phase = .idle
            errorMessage = "本地数据不可用，请重新打开 App"
            return
        }

        do {
            let saved = try TransactionService.save(
                drafts: drafts,
                categories: categories,
                in: context,
                inputType: .voice,
                originalText: originalText,
                coordinate: recordingCoordinate
            )
            lastInserted = saved
            phase = .idle
            showSuccess(for: saved)
        } catch {
            phase = .idle
            errorMessage = error.localizedDescription
        }
    }

    private func showSuccess(for transactions: [LedgerTransaction]) {
        dismissSuccessTask?.cancel()

        let first = transactions.first
        let isIncome = first?.type == .income
        let title: String
        if transactions.count == 1 {
            title = isIncome ? "已记录一笔收入" : "已记录一笔支出"
        } else {
            title = "已记录 \(transactions.count) 笔账单"
        }

        let total = transactions.reduce(Decimal(0)) { $0 + $1.amount }
        let amountText = AmountFormatter.currency(total)

        let detail: String
        if transactions.count == 1, let first {
            let parts = [first.categoryName, first.remark].compactMap { $0 }.filter { !$0.isEmpty }
            detail = parts.joined(separator: " · ")
        } else {
            let names = Array(Set(transactions.map(\.categoryName))).sorted()
            detail = names.joined(separator: "、")
        }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            successInfo = RecordSuccess(
                title: title,
                amount: amountText,
                detail: detail,
                isIncome: isIncome
            )
        }

        dismissSuccessTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                self.successInfo = nil
            }
        }
    }

    private func loadConfig() throws -> AIServiceConfig {
        guard let context = modelContext else {
            throw AIError.invalidRequest("本地数据不可用")
        }
        return try AIConfigLoader.load(context: context)
    }
}
