import SwiftUI
import SwiftData
import UIKit

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    /// 只取数量，不把全部账单加载进内存，弹出设置页更快；导出时再按需查询。
    @State private var transactionCount = 0

    @State private var shareItem: ShareItem?
    @State private var showClearAlert = false
    @State private var errorMessage: String?
    @State private var isShowingError = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    aiSection
                    dataSection
                        .alert("清空全部账单？", isPresented: $showClearAlert) {
                            Button("清空", role: .destructive) { clearAll() }
                            Button("取消", role: .cancel) {}
                        } message: {
                            Text("所有本地账单将被删除，此操作不可恢复。")
                        }
                    aboutSection
                }
                .padding(Theme.pageMargin)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $shareItem) { item in
                ActivityView(items: [item.url])
            }
            .alert("操作失败", isPresented: $isShowingError) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "请稍后重试")
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task { refreshCount() }
        .onChange(of: errorMessage) { _, newValue in
            guard newValue != nil else { return }
            isShowingError = true
        }
        .onChange(of: isShowingError) { _, showing in
            if !showing { errorMessage = nil }
        }
    }

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("AI 模型")

            NavigationLink {
                AIConfigView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Theme.primary)
                        .frame(width: 38, height: 38)
                        .background(Theme.glassFill, in: Circle())

                    VStack(alignment: .leading, spacing: 3) {
                        Text("AI 模型配置")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.surfaceText)
                        Text("API 地址、Key、模型与超时")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                }
                .glassCard(padding: 16, cornerRadius: 22)
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.99))
        }
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("数据管理")

            VStack(spacing: 0) {
                HStack {
                    Text("本地账单")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Text("\(transactionCount) 笔")
                        .font(.amount(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.surfaceText)
                }
                .padding(.vertical, 12)

                Divider().opacity(0.4)

                actionRow(title: "导出 JSON", icon: "square.and.arrow.up") {
                    export(.json)
                }

                Divider().opacity(0.4)

                actionRow(title: "导出 CSV", icon: "tablecells") {
                    export(.csv)
                }

                Divider().opacity(0.4)

                actionRow(title: "清空全部账单", icon: "trash", tint: Theme.error) {
                    showClearAlert = true
                }
            }
            .glassCard(padding: 16, cornerRadius: 22)
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("关于")

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("版本")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Text("1.0")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.surfaceText)
                }
                Text("账单仅保存在本设备。语音识别与 AI 解析过程中，必要文本会发送至相应服务。")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .glassCard(padding: 16, cornerRadius: 22)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, 4)
    }

    private func actionRow(
        title: String,
        icon: String,
        tint: Color = Theme.surfaceText,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                Spacer()
            }
            .foregroundStyle(tint)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.99))
    }

    private enum ExportFormat {
        case json
        case csv
    }

    private func refreshCount() {
        transactionCount = (try? modelContext.fetchCount(FetchDescriptor<LedgerTransaction>())) ?? 0
    }

    private func export(_ format: ExportFormat) {
        do {
            let transactions = try modelContext.fetch(
                FetchDescriptor<LedgerTransaction>(
                    sortBy: [SortDescriptor(\.transactionTime, order: .reverse)]
                )
            )
            let url: URL
            switch format {
            case .json:
                url = try ExportService.exportJSON(transactions)
            case .csv:
                url = try ExportService.exportCSV(transactions)
            }
            shareItem = ShareItem(url: url)
        } catch {
            errorMessage = "导出失败：\(error.localizedDescription)"
        }
    }

    private func clearAll() {
        do {
            try TransactionService.deleteAll(in: modelContext)
            refreshCount()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
