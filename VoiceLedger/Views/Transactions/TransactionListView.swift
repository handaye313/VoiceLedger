import SwiftUI
import SwiftData

/// 当前选中的账单。单独放在一个可观察对象里：
/// 行点击只「写入」它，列表 body 从不「读取」它，所以点开详情时整页不会重算，
/// 只有挂载弹窗的 `DetailSheetHost` 会刷新。
@MainActor
@Observable
final class TransactionSelection {
    var transaction: LedgerTransaction?
}

struct TransactionListView: View {
    @Query(sort: \LedgerTransaction.transactionTime, order: .reverse)
    private var transactions: [LedgerTransaction]
    @Query(sort: \Category.sort) private var categories: [Category]

    @State private var viewModel = TransactionViewModel()
    @State private var selection = TransactionSelection()

    var body: some View {
        // 每次渲染只聚合一次，供汇总卡片与列表共用。
        let groups = viewModel.groups(transactions)
        let summary = viewModel.summary(transactions)
        let icons = CategoryIconLookup(categories)

        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                header
                summaryCard(summary)
                filterRow
                content(groups: groups, icons: icons)
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 12)
            // 系统标签栏会自动加入安全区，这里只留出与内容的间距。
            .padding(.bottom, 24)
        }
        .modifier(DetailSheetHost(selection: selection, icons: icons))
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("账单明细")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.surfaceText)
                Text("按月查看与筛选")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer()

            HStack(spacing: 2) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        viewModel.previousMonth()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(8)
                }
                .buttonStyle(PressableButtonStyle())

                Text(DateDisplay.month(viewModel.selectedMonth))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.surfaceText)
                    .frame(minWidth: 86)

                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        viewModel.nextMonth()
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(8)
                }
                .buttonStyle(PressableButtonStyle())
            }
            .padding(4)
            .floatingGlass(in: Capsule())
        }
    }

    private func summaryCard(_ summary: PeriodSummary) -> some View {
        HStack(spacing: 0) {
            summaryColumn(title: "收入", amount: summary.income, tint: Theme.income)
            Divider().frame(height: 36)
            summaryColumn(title: "支出", amount: summary.expense, tint: Theme.expense)
            Divider().frame(height: 36)
            summaryColumn(
                title: "结余",
                amount: summary.balance,
                tint: summary.balance < 0 ? Theme.expense : Theme.primary
            )
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 16, cornerRadius: 22)
    }

    private func summaryColumn(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
            Text(AmountFormatter.currency(amount))
                .font(.amount(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    /// iOS 26 原生分段控件：系统 Liquid Glass 样式，替代多层自绘材质胶囊。
    private var filterRow: some View {
        HStack {
            Picker("筛选", selection: $viewModel.filter.animation(.easeOut(duration: 0.15))) {
                ForEach(TransactionFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 240)

            Spacer()
        }
    }

    @ViewBuilder
    private func content(groups: [DayGroup], icons: CategoryIconLookup) -> some View {
        if groups.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "tray")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Theme.secondaryText)
                Text("本月暂无账单")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
            .glassCard(padding: 18, cornerRadius: 22)
        } else {
            LazyVStack(spacing: 16) {
                ForEach(groups) { group in
                    DaySection(group: group, icons: icons, selection: selection)
                }
            }
        }
    }
}

/// 挂载详情弹窗。只有这里读取 `selection.transaction`。
private struct DetailSheetHost: ViewModifier {
    @Bindable var selection: TransactionSelection
    let icons: CategoryIconLookup

    func body(content: Content) -> some View {
        content.sheet(item: $selection.transaction) { transaction in
            TransactionDetailView(transaction: transaction, icons: icons)
        }
    }
}

private struct DaySection: View {
    let group: DayGroup
    let icons: CategoryIconLookup
    let selection: TransactionSelection

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(DateDisplay.day(group.day))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)

                Spacer()

                if group.summary.income > 0 {
                    Text("收 \(AmountFormatter.currency(group.summary.income))")
                        .foregroundStyle(Theme.income)
                }
                if group.summary.expense > 0 {
                    Text("支 \(AmountFormatter.currency(group.summary.expense))")
                        .foregroundStyle(Theme.expense)
                }
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 4)

            VStack(spacing: 8) {
                ForEach(group.items) { transaction in
                    TransactionRow(
                        transaction: transaction,
                        icon: icons.icon(for: transaction),
                        selection: selection
                    )
                }
            }
        }
    }
}

/// 单行账单。独立成视图，数据不变时 SwiftUI 可跳过重绘。
private struct TransactionRow: View {
    let transaction: LedgerTransaction
    let icon: String
    let selection: TransactionSelection

    var body: some View {
        Button {
            selection.transaction = transaction
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(transaction.type == .income ? Theme.income : Theme.primary)
                    .frame(width: 40, height: 40)
                    .background(Theme.glassFill, in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))

                VStack(alignment: .leading, spacing: 3) {
                    Text(transaction.categoryName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.surfaceText)
                    HStack(spacing: 6) {
                        Text(DateDisplay.time(transaction.transactionTime))
                        if let remark = transaction.remark, !remark.isEmpty {
                            Text("·")
                            Text(remark).lineLimit(1)
                        }
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                }

                Spacer(minLength: 8)

                Text(AmountFormatter.signed(transaction.amount, type: transaction.type))
                    .font(.amount(size: 15, weight: .semibold))
                    .foregroundStyle(transaction.type == .income ? Theme.income : Theme.expense)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .glassCard(padding: 14, cornerRadius: 20)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.99))
    }
}
