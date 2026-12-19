import SwiftUI

/// 按住说话按钮：按下开始录音，松开结束。录音时显示声波与音量光环。
///
/// 性能说明（iOS 26）：
/// - 主体用 Liquid Glass，不再叠加随音量变化半径的阴影（阴影半径每帧变化需要重新离屏模糊）。
/// - 空闲时的呼吸感改由 SF Symbol 的 `.breathe` 效果提供，只重绘图标，
///   不再用 `repeatForever` 让整个玻璃球持续缩放、逐帧重绘。
/// - 直接读取 `audio.levels`，音量刷新只影响本视图，不会让首页整体重算。
struct VoiceRecordButton: View {
    let phase: HomeViewModel.Phase
    let audio: AudioRecordingService
    var onPress: () -> Void
    var onRelease: () -> Void

    @State private var isPressing = false

    private var levels: [CGFloat] { audio.levels }

    private var isRecording: Bool { phase == .recording }
    private var isBusy: Bool { phase == .transcribing || phase == .parsing }

    /// 当前音量（0...1），用于让外圈光环跟随真实音量缩放。
    private var currentLevel: CGFloat {
        levels.last ?? 0
    }

    /// 录音时由音量驱动，其余时间保持静止。
    private var orbScale: CGFloat {
        isRecording ? 1 + currentLevel * 0.06 : 1
    }

    private func ringScale(at index: Int) -> CGFloat {
        guard isRecording else { return 1 }
        let weight = 1 - CGFloat(index) * 0.18
        return 0.94 + currentLevel * 0.18 * weight
    }

    private func ringOpacity(at index: Int) -> Double {
        guard isRecording else { return 0 }
        return 0.06 + Double(currentLevel) * 0.22
    }

    private var label: String {
        switch phase {
        case .idle: return "按住说话"
        case .recording: return "松开结束"
        case .transcribing: return "识别中…"
        case .parsing: return "AI 解析中…"
        }
    }

    var body: some View {
        ZStack {
            // 录音时外圈光环跟随真实音量扩散，未录音时保持隐藏。
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(Theme.primary.opacity(ringOpacity(at: index)), lineWidth: 1)
                    .frame(width: 172 + CGFloat(index) * 28, height: 172 + CGFloat(index) * 28)
                    .scaleEffect(ringScale(at: index))
            }

            Circle()
                .fill(Theme.primary.opacity(isRecording ? 0.06 + Double(currentLevel) * 0.1 : 0.04))
                .frame(width: 168, height: 168)
                .floatingGlass(in: Circle())
                .scaleEffect(orbScale)

            VStack(spacing: 10) {
                if isRecording {
                    WaveformView(levels: levels, barCount: 20, tint: Theme.primary, barHeight: 42)
                } else {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Theme.primary)
                        .symbolEffect(.breathe, isActive: phase == .idle)
                }

                Text(label)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.surfaceText)
            }
        }
        .frame(width: 236, height: 236)
        .contentShape(Circle())
        .scaleEffect(isPressing && isRecording ? 0.97 : 1)
        .animation(.easeOut(duration: 0.12), value: isPressing)
        .animation(.easeOut(duration: 0.1), value: currentLevel)
        .opacity(isBusy ? 0.7 : 1)
        .allowsHitTesting(!isBusy)
        .gesture(pressGesture)
        .accessibilityLabel("按住说话")
        .accessibilityHint("按住按钮开始录音，松开结束录音")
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
