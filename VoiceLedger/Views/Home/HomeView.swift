import SwiftUI
import SwiftData
import UIKit

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    @Query(sort: \Category.sort) private var categories: [Category]
    @Query(sort: \LedgerTransaction.transactionTime, order: .reverse)
    private var transactions: [LedgerTransaction]

    @State private var viewModel = HomeViewModel()

    // 只保留一个 alert：同一视图挂多个 alert 时 SwiftUI 可能反复弹出。
    private enum AlertKind { case error, permission }
    @State private var alertKind: AlertKind = .error
    @State private var alertMessage = ""
    @State private var isShowingAlert = false

    private var monthSummary: PeriodSummary {
        StatisticsService.summary(for: transactions, in: .month, of: .now)
    }

    private var todaySummary: PeriodSummary {
        StatisticsService.summary(for: transactions, in: .day, of: .now)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    header
                    StatisticsView(month: monthSummary, today: todaySummary)
                    voiceSection
                        .padding(.top, 4)
                }
                .padding(.horizontal, Theme.pageMargin)
                .padding(.top, 12)
                .padding(.bottom, 140)
            }
            if let success = viewModel.successInfo {
                SuccessToast(
                    info: success,
                    onUndo: viewModel.undoLast,
                    onClose: viewModel.dismissSuccess
                )
                .padding(.horizontal, Theme.pageMargin)
                .padding(.bottom, 92)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $viewModel.isShowingConfirmation) {
            DraftConfirmView(
                drafts: viewModel.confirmationDrafts,
                categories: categories,
                onCancel: viewModel.cancelConfirmation,
                onConfirm: viewModel.confirmDrafts
            )
            .pausesBackgroundAnimation()
        }
        .alert(alertKind == .error ? "记账失败" : "需要授权", isPresented: $isShowingAlert) {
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
        // 错误只消费一次：取走后立即清空，避免弹窗因状态残留重复出现。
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
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Voice Ledger")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.surfaceText)
                Text(DateDisplay.todayHeader())
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer()

            SettingsButton()
        }
    }

    private var voiceSection: some View {
        VStack(spacing: 12) {
            VoiceRecordButton(
                phase: viewModel.phase,
                levels: viewModel.audio.levels,
                onPress: {
                    viewModel.startRecording(context: modelContext, categories: categories)
                },
                onRelease: {
                    viewModel.finishRecording()
                }
            )

            RecordingStatusView(phase: viewModel.phase)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SettingsButton: View {
    @State private var showSettings = false

    var body: some View {
        Button {
            showSettings = true
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.surfaceText)
                .frame(width: 42, height: 42)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("设置")
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .pausesBackgroundAnimation()
        }
    }
}
