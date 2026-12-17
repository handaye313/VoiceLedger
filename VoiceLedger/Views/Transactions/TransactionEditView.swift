import SwiftUI
import SwiftData

struct TransactionEditView: View {
    let transaction: LedgerTransaction

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Category.sort) private var categories: [Category]

    @State private var type: TransactionType
    @State private var amountText: String
    @State private var categoryName: String
    @State private var transactionTime: Date
    @State private var paymentMethod: String
    @State private var merchant: String
    @State private var remark: String
    @State private var errorMessage: String?
    @State private var isShowingError = false

    init(transaction: LedgerTransaction) {
        self.transaction = transaction
        _type = State(initialValue: transaction.type)
        _amountText = State(initialValue: AmountFormatter.editingString(transaction.amount))
        _categoryName = State(initialValue: transaction.categoryName)
        _transactionTime = State(initialValue: transaction.transactionTime)
        _paymentMethod = State(initialValue: transaction.paymentMethod ?? "")
        _merchant = State(initialValue: transaction.merchant ?? "")
        _remark = State(initialValue: transaction.remark ?? "")
    }

    private var filteredCategories: [Category] {
        categories.filter { $0.type == type }
    }

    private var isValid: Bool {
        (AmountFormatter.parse(amountText) ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    formCard
                }
                .padding(Theme.pageMargin)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("编辑账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                        .disabled(!isValid)
                }
            }
            .alert("保存失败", isPresented: $isShowingError) {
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

    private var formCard: some View {
        VStack(spacing: 14) {
            Picker("类型", selection: $type) {
                Text("支出").tag(TransactionType.expense)
                Text("收入").tag(TransactionType.income)
            }
            .pickerStyle(.segmented)
            .onChange(of: type) { _, newType in
                let available = categories.filter { $0.type == newType }
                if !available.contains(where: { $0.name == categoryName }) {
                    categoryName = available.first?.name ?? "其他"
                }
            }

            Divider().opacity(0.4)

            HStack {
                fieldTitle("金额")
                Spacer()
                TextField("0.00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.amount(size: 20))
                    .foregroundStyle(Theme.surfaceText)
                    .frame(maxWidth: 170)
            }

            Divider().opacity(0.4)

            HStack {
                fieldTitle("分类")
                Spacer()
                Picker("分类", selection: $categoryName) {
                    ForEach(filteredCategories) { category in
                        Text(category.name).tag(category.name)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.primary)
            }

            Divider().opacity(0.4)

            DatePicker(
                "时间",
                selection: $transactionTime,
                displayedComponents: [.date, .hourAndMinute]
            )
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
            .tint(Theme.primary)

            Divider().opacity(0.4)

            fieldRow("支付方式", text: $paymentMethod, placeholder: "如 微信")
            Divider().opacity(0.4)
            fieldRow("商户", text: $merchant, placeholder: "可选")
            Divider().opacity(0.4)
            fieldRow("备注", text: $remark, placeholder: "可选")
        }
        .glassCard(padding: 16, cornerRadius: 22, useMaterial: false)
    }

    private func fieldTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
    }

    private func fieldRow(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        HStack {
            fieldTitle(title)
            Spacer()
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Theme.surfaceText)
        }
    }

    private func save() {
        guard let amount = AmountFormatter.parse(amountText), amount > 0 else { return }
        let category = filteredCategories.first { $0.name == categoryName }
            ?? filteredCategories.first

        transaction.type = type
        transaction.amount = amount
        if let category {
            transaction.categoryID = category.id
            transaction.categoryName = category.name
        } else {
            transaction.categoryName = categoryName
        }
        transaction.transactionTime = transactionTime
        transaction.paymentMethod = normalized(paymentMethod)
        transaction.merchant = normalized(merchant)
        transaction.remark = normalized(remark)
        transaction.updatedAt = .now

        do {
            try TransactionService.saveChanges(in: modelContext)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func normalized(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
