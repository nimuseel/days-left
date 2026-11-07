import SwiftUI
import DaysLeftKit

/// 도넛 조각 하나(분야 묶음, 분야를 모르면 nil)
struct Slice: Identifiable {
    let group: SpendingGroup?
    let amount: Decimal
    let services: [String]
    let color: Color

    var id: Int { group?.rawValue ?? SpendingGroup.allCases.count }
    var value: Double { NSDecimalNumber(decimal: amount).doubleValue }
    var name: LocalizedStringKey { group?.name ?? "미분류" }
    var symbol: String { group?.symbol ?? "questionmark" }

    /// 묶음 순서대로, 분야를 모르는 서비스는 맨 끝. 색은 사용자가 고른 묶음 색(ChartColors)
    static func make(_ items: [(subscription: Subscription, currency: String, amount: Decimal)], colors: String) -> [Slice] {
        Dictionary(grouping: items) { $0.subscription.resolvedCategory?.group }
            .map { group, items in
                Slice(group: group, amount: items.reduce(0) { $0 + $1.amount },
                      services: items.sorted { $0.amount > $1.amount }.map(\.subscription.serviceName),
                      color: ChartColors.color(group, stored: colors))
            }
            .sorted { $0.id < $1.id }
    }
}
