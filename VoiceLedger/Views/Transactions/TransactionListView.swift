import SwiftUI
import SwiftData

struct TransactionListView: View {
    @Query(sort: \LedgerTransaction.transactionTime, order: .reverse)
    private var transactions: [LedgerTransaction]
    @Query(sort: \Category.sort) private var categories: [Category]

    @State private var viewModel = TransactionViewModel()
    @State private var selectedTransaction: LedgerTransaction?

    private var filtered: [LedgerTransaction] {
        viewModel.filteredTransactions(transactions)
    }

    private var groups: [DayGroup] {
        viewModel.groups(transactions)
    }

    private var summary: PeriodSummary {
        viewModel.summary(transactions)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                header
                summaryCard
                filterRow
                content
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.top, 12)
            .padding(.bottom, 140)
        }
        .sheet(item: $selectedTransaction) { transaction in
            TransactionDetailView(transaction: transaction)
                .pausesBackgroundAnimation()
        }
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
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
        }
    }

    private var summaryCard: some View {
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

    private var filterRow: some View {
        HStack(spacing: 8) {
            ForEach(TransactionFilter.allCases) { filter in
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        viewModel.filter = filter
                    }
                } label: {
                    Text(filter.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(viewModel.filter == filter ? Theme.primary : Theme.secondaryText)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background {
                            if viewModel.filter == filter {
                                Capsule().fill(.ultraThinMaterial)
                                    .overlay(Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
            }
            Spacer()
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
    }

    @ViewBuilder
    private var content: some View {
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
                    daySection(group)
                }
            }
        }
    }

    private func daySection(_ group: DayGroup) -> some View {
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
                    row(for: transaction)
                }
            }
        }
    }

    private func row(for transaction: LedgerTransaction) -> some View {
        Button {
            selectedTransaction = transaction
        } label: {
            HStack(spacing: 12) {
                Image(systemName: iconName(for: transaction))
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
            .glassCard(padding: 14, cornerRadius: 20, useMaterial: false)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.99))
    }

    private func iconName(for transaction: LedgerTransaction) -> String {
        if let category = categories.first(where: { $0.id == transaction.categoryID }) {
            return category.icon
        }
        if let matched = categories.first(where: {
            $0.name == transaction.categoryName && $0.type == transaction.type
        }) {
            return matched.icon
        }
        return "ellipsis.circle.fill"
    }
}
