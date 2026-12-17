import SwiftUI

/// 珍珠雾底 + 柔和棱镜渐变背景（静态）。
///
/// 性能说明：
/// - 色团用径向渐变实现柔边，而不是「实心圆 + blur」，避免大半径高斯模糊。
/// - 背景不做动画：背景一动，叠在其上的所有毛玻璃材质都要逐帧重新模糊，
///   弹窗（sheet）转场时会明显掉帧。
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack {
                Theme.background

                orb(
                    color: 0xDFE0FF,
                    diameter: size.width * 1.0,
                    center: CGPoint(x: -size.width * 0.28, y: -size.height * 0.30)
                )

                orb(
                    color: 0xFFDAD3,
                    diameter: size.width * 0.85,
                    center: CGPoint(x: size.width * 0.42, y: size.height * 0.08)
                )

                orb(
                    color: 0xBEFFDC,
                    diameter: size.width * 0.90,
                    center: CGPoint(x: -size.width * 0.25, y: size.height * 0.44)
                )
            }
            .frame(width: size.width, height: size.height)
            .opacity(colorScheme == .dark ? 0.35 : 1)
        }
        .background(Theme.background)
        .ignoresSafeArea()
    }

    /// 软光斑：渐变从中心向外淡出，`endRadius` 略大于半径以呈现柔边。
    private func orb(color: UInt32, diameter: CGFloat, center: CGPoint) -> some View {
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
            .position(x: center.x, y: center.y)
    }
}
