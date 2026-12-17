import SwiftUI

/// AI 结果存在歧义或缺失字段时，用户确认后才允许保存。
struct DraftConfirmView: View {
    let categories: [Category]
    let onCancel: () -> Void
    let onConfirm: ([TransactionDraft]) -> Void

    @State private var drafts: [EditableDraft]

    init(
        drafts: [TransactionDraft],
        categories: [Category],
        onCancel: @escaping () -> Void,
        onConfirm: @escaping ([TransactionDraft]) -> Void
    ) {
        self.categories = categories
        self.onCancel = onCancel
        self.onConfirm = onConfirm
        _drafts = State(initialValue: drafts.map(EditableDraft.init))
    }

    private var isValid: Bool {
        !drafts.isEmpty && drafts.allSatisfy {
            (AmountFormatter.parse($0.amountText) ?? 0) > 0
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("识别结果存在不确定信息，请确认后保存。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.horizontal, 4)

                    ForEach($drafts) { $draft in
                        card(draft: $draft)
                    }
                }
                .padding(Theme.pageMargin)
                .padding(.bottom, 20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("确认账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let result = drafts.compactMap { $0.toDraft() }
                        guard result.count == drafts.count else { return }
                        onConfirm(result)
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func card(draft: Binding<EditableDraft>) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("类型", selection: draft.type) {
                Text("支出").tag(TransactionType.expense)
                Text("收入").tag(TransactionType.income)
            }
            .pickerStyle(.segmented)

            HStack {
                Text("金额")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                TextField("0.00", text: draft.amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.amount(size: 22))
                    .foregroundStyle(Theme.surfaceText)
                    .frame(maxWidth: 170)
            }

            HStack {
                Text("分类")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                Picker("分类", selection: draft.categoryName) {
                    ForEach(categories.filter { $0.type == draft.wrappedValue.type }) { category in
                        Text(category.name).tag(category.name)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.primary)
            }

            DatePicker(
                "时间",
                selection: draft.transactionTime,
                displayedComponents: [.date, .hourAndMinute]
            )
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
            .tint(Theme.primary)

            HStack {
                Text("备注")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                TextField("可选", text: draft.remark)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Theme.surfaceText)
            }
        }
        .glassCard(padding: 16, cornerRadius: 22, useMaterial: false)
        .onChange(of: draft.wrappedValue.type) { _, newType in
            let available = categories.filter { $0.type == newType }
            if !available.contains(where: { $0.name == draft.wrappedValue.categoryName }) {
                draft.wrappedValue.categoryName = available.first?.name ?? "其他"
            }
        }
    }
}

private struct EditableDraft: Identifiable {
    let id: UUID
    var type: TransactionType
    var amountText: String
    var categoryName: String
    var transactionTime: Date
    var remark: String
    var paymentMethod: String?
    var merchant: String?
    var confidence: Double?

    init(_ draft: TransactionDraft) {
        id = draft.id
        type = draft.type
        amountText = AmountFormatter.editingString(draft.amount)
        categoryName = draft.categoryName
        transactionTime = draft.transactionTime
        remark = draft.remark ?? ""
        paymentMethod = draft.paymentMethod
        merchant = draft.merchant
        confidence = draft.confidence
    }

    func toDraft() -> TransactionDraft? {
        guard let amount = AmountFormatter.parse(amountText), amount > 0 else {
            return nil
        }
        let trimmedRemark = remark.trimmingCharacters(in: .whitespacesAndNewlines)
        return TransactionDraft(
            id: id,
            type: type,
            amount: amount,
            categoryName: categoryName,
            transactionTime: transactionTime,
            paymentMethod: paymentMethod,
            merchant: merchant,
            remark: trimmedRemark.isEmpty ? nil : trimmedRemark,
            confidence: confidence
        )
    }
}
