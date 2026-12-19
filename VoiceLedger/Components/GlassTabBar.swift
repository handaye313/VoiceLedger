import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case transactions
    case summary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .transactions: return "明细"
        case .summary: return "AI汇总"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .transactions: return "list.bullet.rectangle.portrait.fill"
        case .summary: return "sparkles"
        }
    }
}
