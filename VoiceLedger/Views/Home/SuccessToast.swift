import SwiftUI

/// 记账成功后的底部玻璃弹层，支持撤销。
struct SuccessToast: View {
    let info: RecordSuccess
    var onUndo: () -> Void
    var onClose: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(info.isIncome ? Theme.income : Theme.primary)

            VStack(alignment: .leading, spacing: 3) {
                Text(info.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.surfaceText)

                HStack(spacing: 8) {
                    Text(info.amount)
                        .font(.amount(size: 18))
                        .foregroundStyle(Theme.surfaceText)

                    if !info.detail.isEmpty {
                        Text(info.detail)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 8)

            Button("撤销", action: onUndo)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                .buttonStyle(PressableButtonStyle())

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(6)
            }
            .buttonStyle(PressableButtonStyle())
        }
        .glassCard(padding: 16, cornerRadius: 22)
    }
}
