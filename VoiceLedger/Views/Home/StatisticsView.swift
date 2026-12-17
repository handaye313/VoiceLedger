import SwiftUI

/// 首页四宫格统计卡片。
struct StatisticsView: View {
    let month: PeriodSummary
    let today: PeriodSummary

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            metricCard(
                title: "本月支出",
                amount: AmountFormatter.currency(month.expense),
                tint: Theme.expense,
                icon: "arrow.up.right"
            )
            metricCard(
                title: "本月收入",
                amount: AmountFormatter.currency(month.income),
                tint: Theme.income,
                icon: "arrow.down.left"
            )
            metricCard(
                title: "本月结余",
                amount: AmountFormatter.currency(month.balance),
                tint: month.balance < 0 ? Theme.expense : Theme.primary,
                icon: "equal"
            )
            todayCard
        }
    }

    private func metricCard(title: String, amount: String, tint: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(Theme.secondaryText)

            Text(amount)
                .font(.amount(size: 22))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .glassCard(padding: 16, cornerRadius: 22)
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.system(size: 11, weight: .semibold))
                Text("今日收支")
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(Theme.secondaryText)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("支出")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    Text(AmountFormatter.currency(today.expense))
                        .font(.amount(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.expense)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                HStack(spacing: 6) {
                    Text("收入")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    Text(AmountFormatter.currency(today.income))
                        .font(.amount(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.income)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .glassCard(padding: 16, cornerRadius: 22)
    }
}
