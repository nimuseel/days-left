import SwiftUI
import TrialKit

/// 화면 공통 디자인 요소. 색은 Colors.xcassets(밝은·어두운 모드, 대비 4.5:1 이상)에 있다.
enum Theme {
    static let urgent = Color("Urgent")
    static let soon = Color("Soon")
    /// 흰 글씨 대비 5.4:1 이상
    static let hero = LinearGradient(colors: [rgb(0xC4361B), rgb(0xB8202E)], startPoint: .topLeading, endPoint: .bottomTrailing)
    /// 첫 글자 아이콘 색. 모두 흰 글씨 대비 4.5:1 이상
    static let monogram = [0xC4361B, 0xB25000, 0x2E7D32, 0x1565C0, 0x6A1B9A, 0x00838F, 0xAD1457, 0x4E5BA6].map(rgb)

    /// 남은 날에 따른 강조 색. 색만으로 구분하지 않도록 D-n 글자와 "곧 마감" 칩을 함께 보여 준다.
    static func urgency(_ days: Int) -> Color {
        switch days {
        case ..<0: .secondary
        case ...3: urgent
        case ...7: soon
        default: .primary
        }
    }

    private static func rgb(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct ServiceMonogram: View {
    let name: String
    @ScaledMetric(relativeTo: .headline) private var size = 44.0

    var body: some View {
        let initial = name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
        // hashValue는 실행마다 달라지므로 문자 코드 합으로 색을 고른다(같은 이름은 늘 같은 색)
        let color = Theme.monogram[name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Theme.monogram.count]
        Text(verbatim: initial)
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

struct Chip: View {
    let text: LocalizedStringKey
    var color: Color?

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color ?? .primary)
            .background(color?.opacity(0.12) ?? Color(.tertiarySystemFill), in: .capsule)
    }
}

/// D-n. 숫자 대신 VoiceOver는 "해지 마감까지 n일"로 읽는다.
struct Countdown: View {
    let days: Int
    var style: Font.TextStyle = .title2

    var body: some View {
        Group {
            if days < 0 {
                Text("마감 지남")
            } else if days == 0 {
                Text("오늘까지").accessibilityLabel(Text("오늘까지 해지"))
            } else {
                Text("D-\(days)").accessibilityLabel(Text("해지 마감까지 \(days)일"))
            }
        }
        .font(.system(style, design: .rounded, weight: .bold))
        .monospacedDigit()
    }
}

/// 목록의 구독 카드. 편집 화면 맨 위 미리보기에도 쓴다.
struct SubscriptionCard: View {
    let name: String
    let kind: Subscription.Kind
    let cycle: Subscription.Cycle?
    let store: Subscription.Store
    let date: Date
    let price: String?
    var isCancelled = false

    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ s: Subscription) {
        self.init(name: s.serviceName, kind: s.kind, cycle: s.cycle, store: s.store, date: s.date,
                  price: s.priceText, isCancelled: s.status == .cancelled)
    }

    init(name: String, kind: Subscription.Kind, cycle: Subscription.Cycle?, store: Subscription.Store,
         date: Date, price: String?, isCancelled: Bool = false) {
        self.name = name
        self.kind = kind
        self.cycle = cycle
        self.store = store
        self.date = date
        self.price = price
        self.isCancelled = isCancelled
    }

    var body: some View {
        let deadline = Subscription.deadline(for: date, store: store)
        let days = Subscription.daysLeft(until: deadline)
        // 접근성 글자 크기에서는 가로로 놓으면 잘리므로 세로로 쌓는다
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                  : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ServiceMonogram(name: name)
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if name.isEmpty { Text("서비스 이름").foregroundStyle(.secondary) } else { Text(verbatim: name) }
                }
                .font(.headline)
                .lineLimit(2)
                FlowLayout(spacing: 6) { chips(days: days) }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                if isCancelled {
                    Text("해지함").font(.headline).foregroundStyle(.secondary)
                } else {
                    Countdown(days: days).foregroundStyle(Theme.urgency(days))
                    Text("\(deadline.formatted(.dateTime.month().day()))까지")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let price {
                    Text(verbatim: price).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func chips(days: Int) -> some View {
        switch (kind, cycle) {
        case (.trial, _): Chip(text: "무료 체험")
        case (.renewal, .yearly): Chip(text: "연간")
        case (.renewal, .monthly): Chip(text: "월간")
        case (.renewal, nil): Chip(text: "정기 갱신")
        }
        Chip(text: store == .appStore ? "App Store" : "웹·카드")
        if !isCancelled && (0...3).contains(days) {
            Chip(text: "곧 마감", color: Theme.urgent)
        }
    }
}

/// 목록 맨 위: 가장 가까운 마감
struct NextDeadlineCard: View {
    let subscription: Subscription

    var body: some View {
        let deadline = subscription.deadline
        VStack(alignment: .leading, spacing: 10) {
            Label("가장 가까운 마감", systemImage: "alarm.fill")
                .font(.subheadline.weight(.semibold))
            Text(verbatim: subscription.serviceName)
                .font(.title2.bold())
                .lineLimit(2)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Countdown(days: Subscription.daysLeft(until: deadline), style: .largeTitle)
                    Spacer()
                    Text("\(deadline.formatted(.dateTime.month().day()))까지").font(.headline)
                }
                VStack(alignment: .leading) {
                    Countdown(days: Subscription.daysLeft(until: deadline), style: .largeTitle)
                    Text("\(deadline.formatted(.dateTime.month().day()))까지").font(.headline)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.hero, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

/// 구독이 하나도 없을 때. 등록 방법 세 가지를 바로 고를 수 있게 한다.
struct EmptyStateView: View {
    let importScreenshot: () -> Void
    let showBackTap: () -> Void
    let enterManually: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize = 84.0

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "alarm.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.white)
                    .frame(width: iconSize, height: iconSize)
                    .background(Theme.hero, in: .circle)
                    .accessibilityHidden(true)
                Text("등록된 구독이 없어요").font(.title2.bold())
                Text("구독 화면 스크린샷 한 장이면 해지 마감 전에 알려 드려요.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                VStack(spacing: 10) {
                    Button(action: importScreenshot) {
                        Label("스크린샷에서 가져오기", systemImage: "text.viewfinder").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    Button(action: showBackTap) {
                        Label("뒷면 탭으로 등록하는 방법", systemImage: "hand.tap").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button("직접 입력", action: enterManually)
                        .buttonStyle(.borderless)
                }
                .controlSize(.large)
                .padding(.top, 8)
            }
            .padding(32)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
    }
}

/// 칩처럼 짧은 요소를 가로로 늘어놓다가 자리가 모자라면 다음 줄로 넘긴다.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [(indices: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(indices: [Int], width: CGFloat, height: CGFloat)] = []
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if let last = rows.last, last.width + spacing + size.width <= width {
                rows[rows.count - 1].indices.append(index)
                rows[rows.count - 1].width += spacing + size.width
                rows[rows.count - 1].height = max(last.height, size.height)
            } else {
                rows.append(([index], size.width, size.height))
            }
        }
        return rows
    }
}

extension View {
    /// List 안에서 카드처럼 보이게: 구분선·배경을 없애고 여백을 준다
    func cardRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
    }
}
