import Foundation

/// 界面日期文案统一入口（中文）。
enum DateDisplay {
    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .current
        formatter.dateFormat = format
        return formatter
    }

    private static let fullDate = formatter("yyyy年M月d日 EEEE")
    private static let monthTitle = formatter("yyyy年M月")
    private static let dayTitle = formatter("M月d日 EEEE")
    private static let time = formatter("HH:mm")
    private static let full = formatter("yyyy年M月d日 HH:mm")
    private static let fileStamp = formatter("yyyyMMdd-HHmmss")

    static func todayHeader(_ date: Date = .now) -> String { fullDate.string(from: date) }
    static func month(_ date: Date) -> String { monthTitle.string(from: date) }
    static func day(_ date: Date) -> String { dayTitle.string(from: date) }
    static func time(_ date: Date) -> String { time.string(from: date) }
    static func full(_ date: Date) -> String { full.string(from: date) }
    static func fileStamp(_ date: Date = .now) -> String { fileStamp.string(from: date) }
}
