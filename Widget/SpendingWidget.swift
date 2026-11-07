import Charts
import SwiftData
import SwiftUI
import WidgetKit
import DaysLeftKit

/// 월 구독료를 분야 묶음별로 나눈 도넛. 홈 화면 작게·중간만(잠금 화면에는 금액을 두지 않는다)
struct SpendingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Spending", provider: SpendingProvider()) { entry in
            SpendingWidgetView(entry: entry)
                .containerBackground(Theme.canvas, for: .widget)
        }
        .configurationDisplayName("분야별 지출")
        .description("한 달 구독료를 분야별로 나눠 보여 줘요.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct SpendingEntry: TimelineEntry {
    let date: Date
    /// 대표 통화(기기 지역 통화가 먼저). 금액 있는 갱신 구독이 없으면 nil
    let currency: String?
    let slices: [Slice]
    /// 대표 통화 말고도 금액이 있는 통화 수(환율이 없어 따로 합한다)
    let otherCurrencies: Int

    var total: Decimal { slices.reduce(0) { $0 + $1.amount } }
}

struct SpendingProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpendingEntry { Self.sample }

    func getSnapshot(in context: Context, completion: @escaping (SpendingEntry) -> Void) {
        let entry = Self.load()
        completion(context.isPreview && entry.currency == nil ? Self.sample : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpendingEntry>) -> Void) {
        // 날짜가 지나도 월 합계는 그대로라, 앱에서 저장하거나 색을 바꿀 때만 다시 그린다(WidgetLink.reload)
        completion(Timeline(entries: [Self.load()], policy: .never))
    }

    static func load() -> SpendingEntry {
        let context = ModelContext(SharedStore.container)
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        let currencies = Price.monthlyTotals(subscriptions).sums.map(\.currency)
        let colors = Reminders.defaults.string(forKey: ChartColors.key) ?? ""
        let items = Price.monthlyAmounts(subscriptions).items.filter { $0.currency == currencies.first }
        return SpendingEntry(date: .now, currency: currencies.first, slices: Slice.make(items, colors: colors),
                             otherCurrencies: max(0, currencies.count - 1))
    }

    private static let sample = SpendingEntry(date: .now, currency: Price.defaultCurrency(locale: .current), slices: [
        Slice(group: .entertainment, amount: 31_900, services: ["Netflix", "YouTube Premium"], color: ChartColors.color(.entertainment, stored: "")),
        Slice(group: .work, amount: 29_000, services: ["ChatGPT"], color: ChartColors.color(.work, stored: "")),
        Slice(group: .living, amount: 7_890, services: ["쿠팡"], color: ChartColors.color(.living, stored: "")),
    ], otherCurrencies: 0)
}

struct SpendingWidgetView: View {
    let entry: SpendingEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let currency = entry.currency {
                if family == .systemMedium {
                    HStack(spacing: 14) {
                        donut(currency: currency)
                        legend(currency: currency)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("월 구독료").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        donut(currency: currency)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("월 구독료").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Text("금액을 넣은 갱신 구독이 없어요").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .widgetURL(WidgetLink.spending)
    }

    private func donut(currency: String) -> some View {
        Chart(entry.slices) { slice in
            SectorMark(angle: .value("금액", slice.value), innerRadius: .ratio(0.66),
                       angularInset: entry.slices.count > 1 ? 1.5 : 0)
                .cornerRadius(entry.slices.count > 1 ? 3 : 0)
                .foregroundStyle(slice.color)
        }
        .chartBackground { _ in
            VStack(spacing: 0) {
                Text(verbatim: entry.total.formatted(.currency(code: currency)))
                    .font(.system(.subheadline, design: .rounded, weight: .bold).monospacedDigit())
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .privacySensitive()
                if entry.otherCurrencies > 0 {
                    Text("외 \(entry.otherCurrencies)개 통화").font(.system(size: 9)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 18)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func legend(currency: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("월 구독료").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(entry.slices.sorted { $0.amount > $1.amount }.prefix(3)) { slice in
                HStack(spacing: 8) {
                    Image(systemName: slice.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(slice.color, in: .rect(cornerRadius: 6))
                        .accessibilityHidden(true)
                    Text(slice.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(verbatim: slice.amount.formatted(.currency(code: currency)))
                        .font(.subheadline.monospacedDigit())
                        .lineLimit(1)
                        .privacySensitive()
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
