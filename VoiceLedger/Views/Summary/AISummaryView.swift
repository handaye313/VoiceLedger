import SwiftUI
import SwiftData
import UIKit

/// AI 汇总页：上方为问答消息流，下方按住说话向 AI 提问关于账单的问题。
struct AISummaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    @State private var viewModel = AISummaryViewModel()

    private enum AlertKind { case error, permission }
    @State private var alertKind: AlertKind = .error
    @State private var alertMessage = ""
    @State private var isShowingAlert = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        header

                        if viewModel.messages.isEmpty && viewModel.phase == .idle {
                            emptyState
                        }

                        ForEach(viewModel.messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }

                        if viewModel.phase == .asking {
                            thinkingBubble
                                .id("thinking")
                        }
                    }
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.top, 12)
                    // 底部留出悬浮录音按钮的高度；标签栏由系统安全区处理。
                    .padding(.bottom, 84)
                }
                .onChange(of: viewModel.messages.count) { _, _ in
                    scrollToLatest(proxy: proxy)
                }
                .onChange(of: viewModel.phase) { _, _ in
                    scrollToLatest(proxy: proxy)
                }
            }

            SummaryRecordButton(
                phase: viewModel.phase,
                audio: viewModel.audio,
                onPress: {
                    viewModel.startRecording(context: modelContext)
                },
                onRelease: {
                    viewModel.finishRecording()
                }
            )
            .padding(.bottom, 12)
        }
        .alert(alertKind == .error ? "提问失败" : "需要授权", isPresented: $isShowingAlert) {
            if alertKind == .permission {
                Button("前往设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
            Button(alertKind == .error ? "好" : "取消", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .onAppear {
            viewModel.preparePermissions()
        }
        .onChange(of: viewModel.errorMessage) { _, _ in
            guard let message = viewModel.consumeError() else { return }
            alertKind = .error
            alertMessage = message
            isShowingAlert = true
        }
        .onChange(of: viewModel.showPermissionAlert) { _, isRequested in
            guard isRequested else { return }
            viewModel.showPermissionAlert = false
            alertKind = .permission
            alertMessage = "请在系统设置中允许 Voice Ledger 使用麦克风和语音识别。"
            isShowingAlert = true
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("AI汇总")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.surfaceText)
            Text("按住下方按钮提问，AI 会依据你的账单数据回答")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.primary)
            Text("问我任何关于账单的问题")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.surfaceText)
            Text("比如：帮我统计这周花了多少钱")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .glassCard()
        .padding(.top, 24)
    }

    private var thinkingBubble: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            Text("AI 正在结合你的账单数据思考…")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassCard()
    }

    private func scrollToLatest(proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.25)) {
            if viewModel.phase == .asking {
                proxy.scrollTo("thinking", anchor: .bottom)
            } else if let last = viewModel.messages.last {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }
}

/// 单条消息气泡：提问靠右、主色描边；回答靠左、玻璃卡片。
private struct MessageBubble: View {
    let message: AISummaryViewModel.Message

    var body: some View {
        switch message.role {
        case .question:
            HStack {
                Spacer(minLength: 48)
                Text(message.text)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        Theme.primary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Theme.primary.opacity(0.35), lineWidth: 1)
                    )
            }
        case .answer:
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .padding(.top, 3)
                Text(message.text)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.surfaceText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .glassCard()
        }
    }
}
