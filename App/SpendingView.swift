import Charts
import SwiftUI
import DaysLeftKit

/// 월 구독료를 분야 묶음별로 나눠 보여 준다. 환율이 없어 통화마다 따로 그린다
struct SpendingView: View {
    let subscriptions: [Subscription]

    @Environment(\.dismiss) private var dismiss
    @State private var currency: String?
    /// 도넛에서 누른 자리(누적 금액). 조각을 찾아 강조한다
    @State private var angle: Double?
    @State private var selected: Slice.ID?

    var body: some View {
        let subscriptions = subscriptions.filter(\.isAttached)
        let monthly = Price.monthlyAmounts(subscriptions)
        let currencies = Price.monthlyTotals(subscriptions).sums.map(\.currency)
        let shown = currency.flatMap { currencies.contains($0) ? $0 : nil } ?? currencies.first
        let slices = Slice.make(monthly.items.filter { $0.currency == shown })
        let total = slices.reduce(Decimal(0)) { $0 + $1.amount }

        NavigationStack {
            List {
                if currencies.count > 1 {
                    Picker("통화", selection: Binding(get: { shown ?? "" }, set: { currency = $0; selected = nil })) {
                        ForEach(currencies, id: \.self) { code in
                            Text(verbatim: "\(code) \(Price.symbol(for: code))")
                        }
                    }
                    .pickerStyle(.segmented)
                    .cardRow()
                }

                if let shown {
                    // 묶음이 하나여도 그린다(숨기면 차트가 고장 난 것처럼 보인다)
                    donut(slices, total: total, currency: shown).cardRow()
                    VStack(spacing: 0) {
                        ForEach(slices) { slice in
                            legendRow(slice, total: total, currency: shown)
                                .overlay(alignment: .top) { if slice.id != slices.first?.id { Divider() } }
                        }
                    }
                    .padding(.horizontal, Metrics.cardPadding)
                    .cardStyle()
                    .cardRow()
                }

                VStack(alignment: .leading, spacing: 4) {
                    if monthly.missing > 0 { Text("금액 미입력 \(monthly.missing)개") }
                    Text("무료 체험과 해지한 구독은 빼고, 연간 구독은 12로 나눠 더했어요.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .cardRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("지출 분석")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
            }
            .onChange(of: angle) { _, value in
                guard let value else { return }
                var sum = 0.0
                let hit = slices.first { sum += $0.value; return value <= sum }?.id
                selected = hit == selected ? nil : hit
            }
        }
    }

    private func donut(_ slices: [Slice], total: Decimal, currency: String) -> some View {
        let focus = slices.first { $0.id == selected }
        return Chart(slices) { slice in
            SectorMark(angle: .value("금액", slice.value), innerRadius: .ratio(0.62),
                       angularInset: slices.count > 1 ? 1.5 : 0)  // 하나뿐이면 꽉 찬 원이 틈 없이 닫히게
                .cornerRadius(slices.count > 1 ? 4 : 0)
                .foregroundStyle(slice.color)
                .opacity(selected == nil || selected == slice.id ? 1 : 0.35)
        }
        .chartAngleSelection(value: $angle)
        .chartBackground { proxy in
            GeometryReader { geo in
                if let frame = proxy.plotFrame {
                    let rect = geo[frame]
                    VStack(spacing: 2) {
                        Text(focus?.name ?? "월 구독료").font(.subheadline).foregroundStyle(.secondary)
                        Text(verbatim: (focus?.amount ?? total).formatted(.currency(code: currency)))
                            .font(.title2.weight(.bold).monospacedDigit())
                            .minimumScaleFactor(0.6)
                    }
                    .lineLimit(1)
                    .frame(width: rect.width * 0.55)
                    .position(x: rect.midX, y: rect.midY)
                }
            }
        }
        .frame(height: 240)
        .padding(.vertical, Metrics.stack)
        // 같은 내용을 아래 목록이 표처럼 읽어 준다
        .accessibilityHidden(true)
    }

    private func legendRow(_ slice: Slice, total: Decimal, currency: String) -> some View {
        Button {
            selected = selected == slice.id ? nil : slice.id
        } label: {
            HStack(spacing: Metrics.stack) {
                Image(systemName: slice.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(slice.color, in: .rect(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(slice.name).font(.headline)
                    Text(verbatim: slice.services.joined(separator: ", "))
                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: slice.amount.formatted(.currency(code: currency))).font(.headline.monospacedDigit())
                    Text(verbatim: (slice.value / NSDecimalNumber(decimal: total).doubleValue).formatted(.percent.precision(.fractionLength(0))))
                        .font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(selected == slice.id ? Color.primary.opacity(0.06) : .clear)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected == slice.id ? .isSelected : [])
    }
}

/// 도넛 조각 하나(분야 묶음, 분야를 모르면 nil)
private struct Slice: Identifiable {
    let group: SpendingGroup?
    let amount: Decimal
    let services: [String]

    var id: Int { group?.rawValue ?? SpendingGroup.allCases.count }
    var value: Double { NSDecimalNumber(decimal: amount).doubleValue }
    var color: Color { group.map { Theme.chart[$0.rawValue] } ?? Theme.chartUnknown }

    var name: LocalizedStringKey {
        switch group {
        case .entertainment: "엔터테인먼트"
        case .work: "업무·AI"
        case .living: "쇼핑·생활"
        case .learning: "학습·독서"
        case .health: "건강"
        case .other: "기타"
        case nil: "미분류"
        }
    }

    var symbol: String {
        switch group {
        case .entertainment: "play.tv.fill"
        case .work: "briefcase.fill"
        case .living: "bag.fill"
        case .learning: "book.fill"
        case .health: "figure.run"
        case .other: "square.grid.2x2.fill"
        case nil: "questionmark"
        }
    }

    /// 묶음 순서대로(색이 검증된 이웃 순서), 분야를 모르는 서비스는 맨 끝
    static func make(_ items: [(subscription: Subscription, currency: String, amount: Decimal)]) -> [Slice] {
        Dictionary(grouping: items) { Presets.category(for: $0.subscription.serviceName)?.group }
            .map { group, items in
                Slice(group: group, amount: items.reduce(0) { $0 + $1.amount },
                      services: items.sorted { $0.amount > $1.amount }.map(\.subscription.serviceName))
            }
            .sorted { $0.id < $1.id }
    }
}
