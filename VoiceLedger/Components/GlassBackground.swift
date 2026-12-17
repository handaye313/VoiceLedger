import SwiftUI

/// 珍珠雾底 + 柔和棱镜渐变背景，色团会缓慢漂移、呼吸缩放。
///
/// 性能说明：色团用径向渐变实现柔边，而不是「实心圆 + blur」。
/// 大半径高斯模糊在弹窗（sheet）呈现时会被背景的缩放变换逐帧重算，
/// 是弹窗卡顿的主要来源；渐变仅参与纹理合成，过渡期间无需重绘。
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack {
                Theme.background

                orb(
                    color: 0xDFE0FF,
                    diameter: size.width * 1.0,
                    center: CGPoint(x: -size.width * 0.28, y: -size.height * 0.30),
                    drift: CGSize(width: size.width * 0.12, height: size.height * 0.08),
                    stretch: 1.08,
                    duration: 10,
                    delay: 0
                )

                orb(
                    color: 0xFFDAD3,
                    diameter: size.width * 0.85,
                    center: CGPoint(x: size.width * 0.42, y: size.height * 0.08),
                    drift: CGSize(width: -size.width * 0.10, height: size.height * 0.09),
                    stretch: 1.12,
                    duration: 12,
                    delay: 0.9
                )

                orb(
                    color: 0xBEFFDC,
                    diameter: size.width * 0.90,
                    center: CGPoint(x: -size.width * 0.25, y: size.height * 0.44),
                    drift: CGSize(width: size.width * 0.09, height: -size.height * 0.07),
                    stretch: 1.06,
                    duration: 11,
                    delay: 0.45
                )
            }
            .frame(width: size.width, height: size.height)
            .opacity(colorScheme == .dark ? 0.35 : 1)
        }
        .background(Theme.background)
        .ignoresSafeArea()
        .onAppear {
            // 首次布局完成后开始循环动画，避免初始位置跳变。
            animate = true
        }
    }

    /// 软光斑：渐变从中心向外淡出，`endRadius` 略大于半径以覆盖原 blur 的外扩柔边。
    private func orb(
        color: UInt32,
        diameter: CGFloat,
        center: CGPoint,
        drift: CGSize,
        stretch: CGFloat,
        duration: Double,
        delay: Double
    ) -> some View {
        let baseColor = Color(hex: color)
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
            .scaleEffect(animate ? stretch : 0.92)
            // 固定 position + 用 offset 做漂移：position 参与布局，逐帧动画会反复重排大尺寸渐变，
            // 是弹窗转场掉帧的元凶；offset 是纯变换，只在 GPU 合成，转场期间无需重绘。
            .position(x: center.x, y: center.y)
            .offset(
                x: animate ? drift.width : -drift.width,
                y: animate ? drift.height : -drift.height
            )
            .animation(
                reduceMotion ? nil : .easeInOut(duration: duration)
                    .repeatForever(autoreverses: true)
                    .delay(delay),
                value: animate
            )
    }
}
