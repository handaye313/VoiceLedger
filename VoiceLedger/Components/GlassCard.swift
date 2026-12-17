import SwiftUI

private struct GlassCardModifier: ViewModifier {
    let padding: CGFloat
    let cornerRadius: CGFloat
    /// 重复出现的小卡片（如明细列表行）传 false：用半透明填充替代实时模糊材质。
    /// 背景本身是柔和渐变，对它再模糊视觉几乎无差别，但弹窗转场时
    /// 每个材质层都要逐帧重新采样背景，层数过多会掉帧。
    let useMaterial: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                useMaterial
                    ? AnyShapeStyle(.ultraThinMaterial)
                    : AnyShapeStyle(Theme.glassFill),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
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
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.35 : 0.06),
                radius: 18,
                x: 0,
                y: 10
            )
    }
}

extension View {
    func glassCard(
        padding: CGFloat = 18,
        cornerRadius: CGFloat = Theme.cardRadius,
        useMaterial: Bool = true
    ) -> some View {
        modifier(GlassCardModifier(padding: padding, cornerRadius: cornerRadius, useMaterial: useMaterial))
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
