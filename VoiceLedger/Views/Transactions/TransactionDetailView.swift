import SwiftUI
import SwiftData

struct TransactionDetailView: View {
    let transaction: LedgerTransaction

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Category.sort) private var categories: [Category]

    @State private var showEdit = false
    @State private var showDeleteAlert = false
    @State private var errorMessage: String?
    @State private var isShowingError = false

    private var tint: Color {
        transaction.type == .income ? Theme.income : Theme.expense
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    amountHeader
                    infoCard
                    deleteButton
                }
                .padding(Theme.pageMargin)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("账单详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("编辑") { showEdit = true }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showEdit) {
                TransactionEditView(transaction: transaction)
            }
            .alert("操作失败", isPresented: $isShowingError) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "请稍后重试")
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onChange(of: errorMessage) { _, newValue in
            guard newValue != nil else { return }
            isShowingError = true
        }
        .onChange(of: isShowingError) { _, showing in
            if !showing { errorMessage = nil }
        }
    }

    private var amountHeader: some View {
        VStack(spacing: 10) {
            Text(transaction.type.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(tint.opacity(0.12)))

            Text(AmountFormatter.signed(transaction.amount, type: transaction.type))
                .font(.amount(size: 40))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            if let remark = transaction.remark, !remark.isEmpty {
                Text(remark)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 24, cornerRadius: 26, useMaterial: false)
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("分类")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: categoryIcon)
                        .font(.system(size: 13, weight: .medium))
                    Text(transaction.categoryName)
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(Theme.surfaceText)
            }
            .padding(.vertical, 12)

            divider

            infoRow("交易时间", value: DateDisplay.full(transaction.transactionTime))
            divider
            infoRow("支付方式", value: transaction.paymentMethod ?? "未填写")
            divider
            infoRow("商户", value: transaction.merchant ?? "未填写")
            divider
            infoRow("备注", value: transaction.remark ?? "未填写")
            divider
            infoRow("位置", value: transaction.coordinate?.displayText ?? "未记录")
            divider
            infoRow("录入方式", value: transaction.inputType.title)
            divider
            infoRow("创建时间", value: DateDisplay.full(transaction.createdAt))
        }
        .glassCard(padding: 18, cornerRadius: 22, useMaterial: false)
    }

    private var divider: some View {
        Divider().opacity(0.4)
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 16)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.surfaceText)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
    }

    private var deleteButton: some View {
        Button {
            showDeleteAlert = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash")
                Text("删除账单")
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.error)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.glassFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.error.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .alert("删除这笔账单？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) { delete() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后统计会同步更新，此操作不可恢复。")
        }
    }

    private var categoryIcon: String {
        if let category = categories.first(where: { $0.id == transaction.categoryID }) {
            return category.icon
        }
        return categories.first {
            $0.name == transaction.categoryName && $0.type == transaction.type
        }?.icon ?? "ellipsis.circle.fill"
    }

    private func delete() {
        do {
            try TransactionService.delete(transaction, in: modelContext)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
