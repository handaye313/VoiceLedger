import SwiftUI

/// AI 汇总页底部的按住说话胶囊按钮。
struct SummaryRecordButton: View {
    let phase: AISummaryViewModel.Phase
    let levels: [CGFloat]
    var onPress: () -> Void
    var onRelease: () -> Void

    @State private var isPressing = false

    private var isRecording: Bool { phase == .recording }
    private var isBusy: Bool { phase == .transcribing || phase == .asking }

    private var label: String {
        switch phase {
        case .idle: return "按住说话"
        case .recording: return "松开结束"
        case .transcribing: return "识别中…"
        case .asking: return "AI 思考中…"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            if isRecording {
                WaveformView(levels: levels, barCount: 14, tint: Theme.primary, barHeight: 20)
                    .frame(width: 120)
            } else if isBusy {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "mic.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.primary)
            }

            Text(label)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.surfaceText)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
        .shadow(
            color: Theme.primary.opacity(isRecording ? 0.28 : 0.12),
            radius: isRecording ? 22 : 14,
            x: 0,
            y: 8
        )
        .scaleEffect(isPressing && isRecording ? 0.96 : 1)
        .animation(.easeOut(duration: 0.12), value: isPressing)
        .opacity(isBusy ? 0.85 : 1)
        .allowsHitTesting(!isBusy)
        .gesture(pressGesture)
        .accessibilityLabel("按住说话")
        .accessibilityHint("按住按钮开始提问，松开结束录音")
    }

    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard !isPressing, phase == .idle else { return }
                isPressing = true
                onPress()
            }
            .onEnded { _ in
                guard isPressing else { return }
                isPressing = false
                onRelease()
            }
    }
}
