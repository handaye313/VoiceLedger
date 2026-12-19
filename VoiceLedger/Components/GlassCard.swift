import SwiftUI

/// 内容层玻璃卡片：半透明填充 + 渐变高光描边。
///
/// 性能说明（iOS 26）：
/// - 按 Liquid Glass 的分层原则，实时模糊（Liquid Glass / 材质）只用于导航层与悬浮控件，
///   内容卡片不做模糊——背景是静态柔和渐变，模糊与否视觉几乎一致，
///   但每个模糊层在滚动和弹窗转场时都要逐帧重新采样背景。
/// - 不加阴影：SwiftUI 的 `.shadow` 没有预设路径，每张卡片都要单独离屏渲染，
///   列表滚动时是主要掉帧来源。
private struct GlassCardModifier: ViewModifier {
    let padding: CGFloat
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(Theme.glassFill, in: shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(colorScheme == .dark ? 0.28 : 0.8),
                            .white.opacity(0.04)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
    }
}

extension View {
    /// 内容卡片（统计卡、列表行、详情信息块等）。
    func glassCard(
        padding: CGFloat = 18,
        cornerRadius: CGFloat = Theme.cardRadius
    ) -> some View {
        modifier(GlassCardModifier(padding: padding, cornerRadius: cornerRadius))
    }

    /// 悬浮控件（设置按钮、录音按钮、成功提示等）使用系统 Liquid Glass。
    func floatingGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
    }
}

/// 可点击的玻璃胶囊按钮样式：按下轻微缩放。
struct PressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
