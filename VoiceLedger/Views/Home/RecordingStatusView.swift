import SwiftUI

/// 录音按钮下方的状态提示。
struct RecordingStatusView: View {
    let phase: HomeViewModel.Phase

    var body: some View {
        HStack(spacing: 8) {
            switch phase {
            case .idle:
                Text("说一句话，自动生成账单")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)

            case .recording:
                Circle()
                    .fill(Theme.expense)
                    .frame(width: 8, height: 8)
                Text("正在聆听…")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.expense)

            case .transcribing:
                ProgressView()
                    .controlSize(.small)
                Text("正在识别语音…")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)

            case .parsing:
                ProgressView()
                    .controlSize(.small)
                Text("AI 正在解析…")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .frame(height: 20)
    }
}
