import SwiftUI

/// 实时音量波形：最新采样位于中心，向两侧对称递减，直接反映当前音量。
struct WaveformView: View {
    var levels: [CGFloat]
    var barCount: Int = 24
    var tint: Color = Theme.primary
    var barHeight: CGFloat = 46
    var minBarHeight: CGFloat = 3

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule()
                    .fill(tint.opacity(0.9))
                    .frame(width: 3, height: height(at: index))
            }
        }
        .frame(height: barHeight)
        .animation(.easeOut(duration: 0.08), value: levels)
    }

    private func height(at index: Int) -> CGFloat {
        let level = sampleLevel(at: index)
        return max(minBarHeight, min(barHeight, level * barHeight))
    }

    /// 中心取最新的音量，越往两侧取越早的采样，形成对称音波。
    private func sampleLevel(at index: Int) -> CGFloat {
        guard !levels.isEmpty else { return 0 }

        let center = Double(barCount - 1) / 2
        let distance = abs(Double(index) - center)
        let maxDistance = max(center, 1)
        // 中心为 1，边缘为 0。
        let recency = 1 - min(1, distance / maxDistance)

        let sampleIndex = min(levels.count - 1, Int((recency * Double(levels.count - 1)).rounded()))
        return levels[sampleIndex]
    }
}
