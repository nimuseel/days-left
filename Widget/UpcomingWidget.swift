import SwiftData
import SwiftUI
import WidgetKit
import DaysLeftKit

/// 다가오는 해지 마감. 홈 화면(작게·중간)과 잠금 화면(원형·사각형·한 줄). 잠금 화면에는 금액을 보이지 않는다
struct UpcomingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Upcoming", provider: UpcomingProvider()) { entry in
            UpcomingWidgetView(entry: entry)
                .containerBackground(Theme.canvas, for: .widget)
        }
        .configurationDisplayName("다가오는 마감")
        .description("해지 마감이 가까운 구독을 보여 줘요.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

/// 위젯에 넘기는 구독 값. SwiftData 객체는 저장소 밖으로 들고 나가지 않는다
struct UpcomingItem: Identifiable {
    let id: UUID
    let name: String
    let icon: String?
    let colorIndex: Int?
    let category: ServiceCategory?
    let price: String?
    let date: Date
    let cycle: Subscription.Cycle?
    let store: Subscription.Store

    /// now 기준 해지 마감. 갱신은 앱을 열지 않아 지난 갱신일이 남아 있어도 다음 주기로 넘겨 계산한다
    func deadline(at now: Date) -> Date {
        let next = cycle.map { Subscription.rolledOver(date: date, cycle: $0, store: store, now: now) } ?? date
        return Subscription.deadline(for: next, store: store)
    }
}

struct UpcomingEntry: TimelineEntry {
    let date: Date
    let items: [UpcomingItem]

    /// 이 시점에 마감이 남은 구독, 가까운 순
    var upcoming: [(item: UpcomingItem, days: Int)] {
        items.map { ($0, Subscription.daysLeft(until: $0.deadline(at: date), now: date)) }
            .filter { $0.1 >= 0 }
            .sorted { $0.1 < $1.1 }
    }
}

struct UpcomingProvider: TimelineProvider {
    func placeholder(in context: Context) -> UpcomingEntry {
        UpcomingEntry(date: .now, items: Self.samples)
    }

    func getSnapshot(in context: Context, completion: @escaping (UpcomingEntry) -> Void) {
        let items = Self.load()
        // 위젯 고르는 화면에서 구독이 없으면 예시로 모양을 보여 준다
        completion(UpcomingEntry(date: .now, items: context.isPreview && items.isEmpty ? Self.samples : items))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpcomingEntry>) -> Void) {
        let items = Self.load()
        // 남은 날은 자정마다 바뀐다. 앱에서 저장하면 그때 다시 그린다(WidgetLink.reload)
        let today = Calendar.current.startOfDay(for: .now)
        let midnights = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        let entries = [UpcomingEntry(date: .now, items: items)] + midnights.map { UpcomingEntry(date: $0, items: items) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    static func load() -> [UpcomingItem] {
        let context = ModelContext(SharedStore.container)
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        return subscriptions.filter { $0.status != .cancelled }.map {
            UpcomingItem(id: $0.uuid, name: $0.serviceName, icon: $0.icon, colorIndex: $0.colorIndex,
                         category: $0.category, price: SubscriptionCard.priceLabel($0.priceText, share: $0.shareText),
                         date: $0.date, cycle: $0.kind == .renewal ? $0.cycle : nil, store: $0.store)
        }
    }

    private static let samples: [UpcomingItem] = [("Netflix", 2, "₩17,000"), ("YouTube Premium", 5, "₩14,900"), ("ChatGPT", 12, "$20")]
        .map { name, days, price in
            UpcomingItem(id: UUID(), name: name, icon: nil, colorIndex: nil, category: nil, price: price,
                         date: Calendar.current.date(byAdding: .day, value: days + 1, to: .now)!, cycle: nil, store: .web)
        }
}

struct UpcomingWidgetView: View {
    let entry: UpcomingEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let upcoming = entry.upcoming
        switch family {
        case .accessoryInline:
            if let first = upcoming.first {
                Text(verbatim: "\(first.item.name) ") + Text(Self.shortCountdown(first.days))
            } else {
                Text("다가오는 마감이 없어요")
            }
        case .accessoryCircular:
            circular(upcoming.first)
        case .accessoryRectangular:
            rectangular(upcoming)
        case .systemMedium:
            medium(upcoming)
        default:
            small(upcoming)
        }
    }

    // MARK: 홈 화면

    private func small(_ upcoming: [(item: UpcomingItem, days: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            Spacer(minLength: 0)
            if let first = upcoming.first {
                ServiceIcon(name: first.item.name, icon: first.item.icon, colorIndex: first.item.colorIndex,
                            category: first.item.category, size: 36)
                Text(verbatim: first.item.name).font(.headline).lineLimit(1)
                Countdown(days: first.days, style: .title2).foregroundStyle(Theme.urgency(first.days))
                if upcoming.count > 1 {
                    Text("외 \(upcoming.count - 1)개").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                empty
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(upcoming.first.map { WidgetLink.subscription($0.item.id) } ?? WidgetLink.today)
    }

    private func medium(_ upcoming: [(item: UpcomingItem, days: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if upcoming.isEmpty {
                Spacer(minLength: 0)
                empty
                Spacer(minLength: 0)
            } else {
                ForEach(upcoming.prefix(3), id: \.item.id) { row in
                    Link(destination: WidgetLink.subscription(row.item.id)) {
                        HStack(spacing: 10) {
                            ServiceIcon(name: row.item.name, icon: row.item.icon, colorIndex: row.item.colorIndex,
                                        category: row.item.category, size: 26)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: row.item.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                if let price = row.item.price {
                                    Text(verbatim: price).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        .privacySensitive()
                                }
                            }
                            Spacer(minLength: 4)
                            Countdown(days: row.days, style: .headline).foregroundStyle(Theme.urgency(row.days))
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.today)
    }

    private var header: some View {
        Text("다가오는 마감").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }

    private var empty: some View {
        Label("다가오는 마감이 없어요", systemImage: "checkmark.circle")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    // MARK: 잠금 화면(금액 없음)

    private func circular(_ first: (item: UpcomingItem, days: Int)?) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            if let first {
                VStack(spacing: 0) {
                    Text(Self.shortCountdown(first.days))
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .minimumScaleFactor(0.6)
                    Text(verbatim: first.item.name).font(.system(size: 9)).lineLimit(1)
                }
                .padding(.horizontal, 4)
            } else {
                Image(systemName: "checkmark")
            }
        }
        .widgetURL(first.map { WidgetLink.subscription($0.item.id) } ?? WidgetLink.today)
        .accessibilityElement(children: .combine)
    }

    private func rectangular(_ upcoming: [(item: UpcomingItem, days: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("다가오는 마감").font(.caption2.weight(.semibold)).widgetAccentable()
            if upcoming.isEmpty {
                Text("다가오는 마감이 없어요").font(.caption)
            }
            ForEach(upcoming.prefix(2), id: \.item.id) { row in
                HStack {
                    Text(verbatim: row.item.name).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(Self.shortCountdown(row.days)).fontWeight(.semibold)
                }
                .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(upcoming.first.map { WidgetLink.subscription($0.item.id) } ?? WidgetLink.today)
    }

    /// 좁은 자리용 남은 날("D-3", 오늘이면 "오늘")
    static func shortCountdown(_ days: Int) -> LocalizedStringKey {
        days == 0 ? "오늘" : "D-\(days)"
    }
}
