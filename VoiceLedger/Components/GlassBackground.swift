import SwiftUI

/// 珍珠雾底 + 柔和棱镜渐变背景，色团会缓慢漂移、呼吸缩放。
///
/// 性能说明：
/// - 色团用径向渐变实现柔边，而不是「实心圆 + blur」，避免大半径高斯模糊逐帧重算。
/// - 动画由可暂停的 `TimelineView` 驱动，而非 `repeatForever`：
///   背景一动，叠在其上的所有毛玻璃材质都要逐帧重新模糊；弹窗（sheet）转场时
///   系统还会把底层页面缩放裁切成卡片，二者叠加是弹出卡顿的主要来源。
///   因此弹窗展示期间（见 `pausesBackgroundAnimation()`）背景冻结在当前帧，关闭后从原处继续。
/// - 色团漂移周期 10s 以上、位移很小，30fps 与 60fps 视觉无差别，因此限帧以减轻主线程与模糊开销。
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(BackgroundAnimationState.self) private var animationState

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isPaused)) { context in
                let time = animationState.elapsed(at: context.date)

                ZStack {
                    Theme.background

                    orb(
                        color: 0xDFE0FF,
                        diameter: size.width * 1.0,
                        center: CGPoint(x: -size.width * 0.28, y: -size.height * 0.30),
                        drift: CGSize(width: size.width * 0.12, height: size.height * 0.08),
                        stretch: 1.08,
                        duration: 10,
                        delay: 0,
                        time: time
                    )

                    orb(
                        color: 0xFFDAD3,
                        diameter: size.width * 0.85,
                        center: CGPoint(x: size.width * 0.42, y: size.height * 0.08),
                        drift: CGSize(width: -size.width * 0.10, height: size.height * 0.09),
                        stretch: 1.12,
                        duration: 12,
                        delay: 0.9,
                        time: time
                    )

                    orb(
                        color: 0xBEFFDC,
                        diameter: size.width * 0.90,
                        center: CGPoint(x: -size.width * 0.25, y: size.height * 0.44),
                        drift: CGSize(width: size.width * 0.09, height: -size.height * 0.07),
                        stretch: 1.06,
                        duration: 11,
                        delay: 0.45,
                        time: time
                    )
                }
                .frame(width: size.width, height: size.height)
                .opacity(colorScheme == .dark ? 0.35 : 1)
            }
        }
        .background(Theme.background)
        .ignoresSafeArea()
        .onChange(of: isPaused, initial: true) { _, paused in
            animationState.setPaused(paused)
        }
    }

    private var isPaused: Bool {
        reduceMotion || animationState.isSuspended
    }

    /// 软光斑：渐变从中心向外淡出，`endRadius` 略大于半径以覆盖原 blur 的外扩柔边。
    /// 进度用余弦往返（等价于 easeInOut + autoreverse），`duration` 为单程时长。
    private func orb(
        color: UInt32,
        diameter: CGFloat,
        center: CGPoint,
        drift: CGSize,
        stretch: CGFloat,
        duration: Double,
        delay: Double,
        time: TimeInterval
    ) -> some View {
        let baseColor = Color(hex: color)
        let progress = Self.progress(time: time, duration: duration, delay: delay)
        let scale = 0.92 + (stretch - 0.92) * progress
        let direction = progress * 2 - 1

        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        baseColor.opacity(0.9),
                        baseColor.opacity(0.75),
                        baseColor.opacity(0)
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: diameter * 0.6
                )
            )
            .frame(width: diameter, height: diameter)
            .scaleEffect(scale)
            // 固定 position + 用 offset 做漂移：offset 是纯变换，不触发大尺寸渐变重排。
            .position(x: center.x, y: center.y)
            .offset(x: drift.width * direction, y: drift.height * direction)
    }

    /// 0→1→0 往返进度，起点为 0（缩小、反向漂移的位置）。
    static func progress(time: TimeInterval, duration: Double, delay: Double) -> CGFloat {
        let t = max(0, time - delay)
        return CGFloat((1 - cos(.pi * t / duration)) / 2)
    }
}

/// 背景动画的全局开关与「有效时间」时钟。
///
/// 暂停期间不累计时间，恢复后色团从冻结处继续，不会跳变。
@MainActor
@Observable
final class BackgroundAnimationState {
    /// 当前遮挡背景的弹窗数量；> 0 时背景暂停。
    private(set) var suspensionCount = 0

    @ObservationIgnored private var accumulated: TimeInterval = 0
    @ObservationIgnored private var resumedAt: Date?

    var isSuspended: Bool { suspensionCount > 0 }

    func suspend() { suspensionCount += 1 }

    func resume() { suspensionCount = max(0, suspensionCount - 1) }

    func setPaused(_ paused: Bool, now: Date = .now) {
        if paused, let resumedAt {
            accumulated += now.timeIntervalSince(resumedAt)
            self.resumedAt = nil
        } else if !paused, resumedAt == nil {
            resumedAt = now
        }
    }

    func elapsed(at date: Date) -> TimeInterval {
        guard let resumedAt else { return accumulated }
        return accumulated + max(0, date.timeIntervalSince(resumedAt))
    }
}

private struct PausesBackgroundAnimation: ViewModifier {
    @Environment(BackgroundAnimationState.self) private var animationState: BackgroundAnimationState?
    @State private var isActive = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !isActive else { return }
                isActive = true
                animationState?.suspend()
            }
            .onDisappear {
                guard isActive else { return }
                isActive = false
                animationState?.resume()
            }
    }
}

extension View {
    /// 用于弹窗内容：展示期间（含弹出动画）暂停底层背景动画，关闭后恢复。
    func pausesBackgroundAnimation() -> some View {
        modifier(PausesBackgroundAnimation())
    }
}
