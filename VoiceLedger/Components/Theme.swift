import SwiftUI
import UIKit

/// Prism Glass 设计 token。颜色同时适配浅色/深色模式。
enum Theme {
    static let primary = Color.adaptive(light: 0x1F31CE, dark: 0xBDC2FF)
    static let income = Color.adaptive(light: 0x006C4A, dark: 0x66DCA7)
    static let expense = Color.adaptive(light: 0x961400, dark: 0xFFB4A5)
    static let background = Color.adaptive(light: 0xF8F9FC, dark: 0x111416)
    static let surfaceText = Color.adaptive(light: 0x191C1E, dark: 0xE1E2E5)
    static let secondaryText = Color.adaptive(light: 0x454655, dark: 0xC5C5D8)
    static let outline = Color.adaptive(light: 0x757687, dark: 0x8F8FA1)
    static let error = Color.adaptive(light: 0xBA1A1A, dark: 0xFFB4AB)

    static let pageMargin: CGFloat = 20
    static let cardRadius: CGFloat = 24
    static let sectionSpacing: CGFloat = 24

    /// 玻璃卡片的轻量填充：替代实时模糊材质的半透明底色。
    /// 用于列表行等重复元素——背景本身已是柔和渐变，模糊与否视觉几乎一致。
    static let glassFill = Color.adaptive(light: 0xFFFFFF, dark: 0x1D2023).opacity(0.62)
}

extension Color {
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: Double(alpha)
        )
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Font {
    /// 金额等数字使用等宽数字，保证对齐。
    static func amount(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }
}
