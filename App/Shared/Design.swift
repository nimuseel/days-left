import SwiftUI
import DaysLeftKit

/// 여백·모서리 기준 값. 화면마다 숫자를 직접 쓰지 않고 이 값을 쓴다.
enum Metrics {
    /// 화면 좌우 여백(카드 바깥)
    static let screenMargin: CGFloat = 16
    /// 카드 안쪽 여백
    static let cardPadding: CGFloat = 16
    /// 카드·패널 안 요소 사이
    static let stack: CGFloat = 12
    /// 덩어리(카드, 버튼 묶음) 사이
    static let section: CGFloat = 24
    static let cardRadius: CGFloat = 20
    static let panelRadius: CGFloat = 24
    static let pillRadius: CGFloat = 14
    /// 넓은 화면(아이폰 듀오 안쪽)에서 목록·폼의 최대 폭
    static let readableWidth: CGFloat = 680
}

/// 화면 공통 디자인 요소. 색은 Colors.xcassets(밝은·어두운 모드, 대비 4.5:1 이상)에 있다.
enum Theme {
    /// 팔레트 https://colorhunt.co/palette/fcf8e8d4e2d4ecb390df7861 (크림·세이지·피치·테라코타) 기준.
    /// 팔레트 색은 밝아서 글자로 쓰면 대비가 부족하다(테라코타 2.8:1, 피치 1.7:1).
    /// 그래서 원래 색은 면·막대·점에, 같은 계열을 진하게 만든 색은 글자와 흰 글씨 버튼에 쓴다. 글자는 모두 4.5:1 이상.
    static let canvas = Color("Canvas")      // FCF8E8 크림 / 16140F
    static let card = Color("Card")          // FFFFFF / 23201A
    /// "오늘" 패널 바탕: D4E2D4 세이지 / 25302A
    static let glow = Color("Glow")
    /// 패널 위 흐린 글자. 기본 글자색 60%면 밝은 5.2:1, 어두운 6.0:1
    static let dim = Color.primary.opacity(0.6)

    /// 다가오는 마감(3일 이내). 글자 A9402B / F2957F, 면·점·막대는 팔레트 테라코타 DF7861
    static let urgent = Color("Urgent")
    static let urgentFill = Color("UrgentFill")
    /// 일주일 이내 마감. 글자 80531F / F0C29E, 면·점·막대는 팔레트 피치 ECB390
    static let soon = Color("Soon")
    static let soonFill = Color("SoonFill")

    /// 주요 색(진한 세이지). 오늘 표시·주요 버튼, 흰 글씨 7.0:1
    static let prominent = rgb(0x3A6247)
    /// 오늘 표시. 어두운 화면에서 진한 세이지는 패널과 대비가 1.97:1이라 밝은 세이지 + 어두운 글자로 바꾼다(패널 대비 7.7:1, 글자 10.4:1)
    static let todayPill = Color("TodayPill")
    static let onTodayPill = Color("OnTodayPill")
    /// 오늘 마감의 "해지하러 가기" 버튼. 다가오는 마감 계열(진한 테라코타), 흰 글씨 6.1:1
    static let urgentAction = rgb(0xA9402B)
    /// 서비스 아이콘 색. 팔레트에 어울리는 흙빛 계열, 모두 흰 글씨 대비 5.8:1 이상. 순서는 ServiceCategory.colorIndex와 맞춘다
    static let monogram = [0xA9402B, 0x3A6247, 0x80531F, 0x2F5D73, 0x6B4E7A, 0x5B6B2F, 0x8C3B57, 0x3F4F75].map(rgb)
    /// 지출 분석 차트 색(SpendingGroup 순서: 엔터·업무·생활·학습·건강·기타). 조각을 이 순서로 그려 이웃끼리만 붙는다.
    /// 어두운 카드(#23201A) 위에서 dataviz 검증 통과(밝기·채도·이웃 쌍 색약 구분·대비 3:1, 처음과 끝도 이웃으로 검사)
    static let chart = [0xE0704F, 0x4F8FD6, 0xBC8722, 0xD06A9A, 0x6E9E3A, 0x8A86E8].map(rgb)
    /// 분야를 모르는 서비스의 차트 색(카드 대비 3.7:1). 채도를 빼 묶음 색과 섞이지 않게 한다
    static let chartUnknown = rgb(0x7D786F)
    /// 분야를 모르는 서비스의 아이콘 색: 앱 아이콘 배경(세이지 그라데이션)의 진한 쪽. 흰 굵은 글자 대비 3.4:1(큰 글자 기준 3:1 이상)
    static let appIconSage = rgb(0x6E9475)
    /// 색 고르기에서 VoiceOver가 읽을 이름(monogram과 같은 순서)
    static let monogramNames: [LocalizedStringResource] = ["테라코타", "세이지", "갈색", "청록", "자주", "올리브", "베리", "남색"]

    /// 남은 날에 따른 글자 색. 색만으로 구분하지 않도록 D-n 글자와 "곧 마감" 칩을 함께 보여 준다.
    static func urgency(_ days: Int) -> Color {
        switch days {
        case ..<0: .secondary
        case ...3: urgent
        case ...7: soon
        default: .primary
        }
    }

    /// 남은 날에 따른 면·점·막대 색
    static func urgencyFill(_ days: Int) -> Color {
        switch days {
        case ..<0: .secondary.opacity(0.4)
        case ...3: urgentFill
        case ...7: soonFill
        default: .accentColor
        }
    }

    private static func rgb(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// 서비스 아이콘. 사용자가 고른 아이콘·색 → 프리셋 서비스의 실제 앱 아이콘 → 분야 기호 → 첫 글자 순으로 정한다.
/// 앱 아이콘은 앱에 넣어 둔 것만 쓰고(인터넷 요청 없음) 변형하지 않는다. 상표 고지는 설정 화면에 있다
struct ServiceIcon: View {
    let name: String
    var icon: String? = nil
    var colorIndex: Int? = nil
    /// 사용자가 고른 분야. nil이면 이름으로 추측한다
    var category: ServiceCategory? = nil
    var size: CGFloat = 44
    @ScaledMetric(relativeTo: .headline) private var scale = 1.0

    var body: some View {
        let side = size * scale
        if icon == nil, colorIndex == nil, let logo = Presets.logo(for: name) {
            Image(logo)
                .resizable()
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
                .overlay {  // 어두운 아이콘이 배경에 묻히지 않게 옅은 테두리
                    RoundedRectangle(cornerRadius: side * 0.225, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
                }
                .accessibilityHidden(true)
        } else {
            symbolIcon(side: side)
        }
    }

    private func symbolIcon(side: CGFloat) -> some View {
        let category = category ?? Presets.category(for: name)
        // 분야를 모르는 이름은 앱 아이콘 색 하나로 둔다(이름 글자로 색을 정하면 입력할 때마다 색이 바뀌어 눈이 아프다)
        let background = colorIndex.map { Theme.monogram[$0 % Theme.monogram.count] }
            ?? category.map { Theme.monogram[$0.colorIndex] } ?? Theme.appIconSage
        return Group {
            switch ServiceIconChoice(encoded: icon) {
            case .symbol(let symbol):
                Image(systemName: symbol).font(.system(size: side * 0.42, weight: .semibold))
            case .text(let text):
                Text(verbatim: text).font(.system(size: side * 0.48, weight: .bold, design: .rounded))
            case nil:
                if let category {
                    Image(systemName: category.symbol).font(.system(size: side * 0.42, weight: .semibold))
                } else {
                    Text(verbatim: name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?")
                        .font(.system(size: side * 0.4, weight: .bold, design: .rounded))
                }
            }
        }
        .foregroundStyle(.white)
        .frame(width: side, height: side)
        .background(background, in: .rect(cornerRadius: side * 0.28))
        .animation(.easeInOut(duration: 0.25), value: category)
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
    var icon: String? = nil
    var colorIndex: Int? = nil
    var category: ServiceCategory? = nil

    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ s: Subscription) {
        self.init(name: s.serviceName, kind: s.kind, cycle: s.cycle, store: s.store, date: s.date,
                  price: Self.priceLabel(s.priceText, share: s.shareText), isCancelled: s.status == .cancelled, icon: s.icon, colorIndex: s.colorIndex, category: s.category)
    }

    init(name: String, kind: Subscription.Kind, cycle: Subscription.Cycle?, store: Subscription.Store,
         date: Date, price: String?, isCancelled: Bool = false, icon: String? = nil, colorIndex: Int? = nil,
         category: ServiceCategory? = nil) {
        self.name = name
        self.kind = kind
        self.cycle = cycle
        self.store = store
        self.date = date
        self.price = price
        self.isCancelled = isCancelled
        self.icon = icon
        self.colorIndex = colorIndex
        self.category = category
    }

    var body: some View {
        let deadline = Subscription.deadline(for: date, store: store)
        let days = Subscription.daysLeft(until: deadline)
        // 접근성 글자 크기에서는 가로로 놓으면 잘리므로 세로로 쌓는다
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                  : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ServiceIcon(name: name, icon: icon, colorIndex: colorIndex, category: category)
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
        .padding(Metrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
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

/// 화면 머리의 원형 아이콘(빈 화면, 스크린샷 탭)
struct IconBadge: View {
    let systemName: String
    @ScaledMetric(relativeTo: .largeTitle) private var size = 84.0

    var body: some View {
        Image(systemName: systemName)
            .font(.largeTitle)
            .foregroundStyle(Theme.onTodayPill)
            .frame(width: size, height: size)
            .background(Theme.todayPill, in: .circle)
            .accessibilityHidden(true)
    }
}

/// 구독이 하나도 없을 때. 처음 쓰는 사람이 바로 고를 등록 방법 두 가지만 보여 준다.
struct EmptyStateView: View {
    let importScreenshot: () -> Void
    let enterManually: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.stack + 4) {
                IconBadge(systemName: "alarm.fill")
                Text("등록된 구독이 없어요").font(.title2.bold())
                Text("구독 화면 스크린샷 한 장이면 해지 마감 전에 알려 드려요.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                VStack(spacing: 10) {
                    Button(action: importScreenshot) {
                        Label("스크린샷에서 가져오기", systemImage: "text.viewfinder").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.prominent)
                    Button(action: enterManually) {
                        Label("직접 입력", systemImage: "square.and.pencil").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .controlSize(.large)
                .padding(.top, Metrics.stack)
            }
            .padding(.horizontal, Metrics.screenMargin * 2)
            .padding(.vertical, Metrics.section + 8)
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

/// 앱 바탕. 고정된 그라데이션은 스크롤할 때 내용과 따로 놀아서 단색으로 두고, 색은 내용(오늘 패널)에 붙인다
struct AppBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

extension View {
    /// 카드 배경. 그림자는 카드를 떠 보이게 해서, 바탕과 같은 계열의 얇은 테두리로 경계만 준다
    func cardStyle(cornerRadius: CGFloat = Metrics.cardRadius) -> some View {
        background(Theme.card, in: .rect(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color("Hairline")))
    }

    /// List 안에서 카드처럼 보이게: 구분선·배경을 없애고 여백을 준다
    func cardRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: Metrics.screenMargin, bottom: 6, trailing: Metrics.screenMargin))
    }

    /// 아이폰 듀오 안쪽 화면처럼 넓을 때 목록·폼 폭을 읽기 좋게 줄여 가운데에 둔다.
    /// 반쯤 접어 세로 접힘선이 생기면 접힘 왼쪽 반에만 둔다(버튼이 접힘 위에 걸리지 않게).
    /// 폭을 자르지 않고 스크롤 내용 여백만 늘려서, 양옆 빈 곳에서도 스크롤된다
    func readableWidth() -> some View {
        modifier(ReadableWidth())
    }
}

private struct ReadableWidth: ViewModifier {
    /// nil이면 시스템 기본 여백(좁은 화면은 지금과 같다)
    struct Margins: Equatable {
        var leading: CGFloat?
        var trailing: CGFloat?
    }

    @State private var margins = Margins()

    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, margins.leading, for: .scrollContent)
            .contentMargins(.trailing, margins.trailing, for: .scrollContent)
            .onGeometryChange(for: Margins.self) { proxy in
                let width = proxy.size.width
                // 접힘선이 세로로 지나가면 그 왼쪽까지만 쓴다
                let usable = Self.foldMinX(proxy) ?? width
                let extra = (usable - Metrics.readableWidth) / 2
                // 여백을 직접 정하면 안전 영역(옆으로 간 탭 바 등)이 더해지지 않아서 직접 더한다
                let safe = proxy.safeAreaInsets
                let side: CGFloat? = extra > 0 ? extra : nil
                return Margins(
                    leading: side.map { safe.leading + $0 },
                    trailing: usable < width
                        ? safe.trailing + width - usable + (side ?? Metrics.screenMargin)
                        : side.map { safe.trailing + $0 })
            } action: { margins = $0 }
    }

    nonisolated private static func foldMinX(_ proxy: GeometryProxy) -> CGFloat? {
        guard #available(iOS 27.1, *) else { return nil }
        return proxy.reservedRegions(kind: .division)
            .first { $0.isActive && $0.frame.height > $0.frame.width && $0.frame.minX > 0 }?
            .frame.minX
    }
}

/// 목록·폼 칸 안에 붙인 확인 창은 칸이 다시 그려질 때(밀기 버튼이 닫히거나 눌림 표시가 풀릴 때) 바로 닫힌다.
/// 그래서 칸의 위치만 기억해 두고, 확인 창은 칸 밖 같은 자리의 빈 뷰에 붙여 그 칸에서 뜨게 한다.
/// 위치가 바뀔 때마다 화면을 다시 그리지 않도록 관찰하지 않는 저장소에 둔다.
@MainActor
final class AnchorFrames {
    var frames: [AnyHashable: CGRect] = [:]
}

extension View {
    /// 이 뷰의 화면 위치를 기록한다
    func recordAnchor(_ id: AnyHashable, in store: AnchorFrames) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { store.frames[id] = $0 }
    }

    /// rect(화면 좌표) 자리에서 뜨는 확인 창. 목록·폼 자체에 붙인다
    func confirmationDialog<A: View, M: View>(_ title: Text, isPresented: Binding<Bool>, anchor rect: CGRect?,
                                              @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View {
        let actions = actions(), message = message()
        return overlay {
            GeometryReader { proxy in
                // 화면마다 안전 영역·시트 구조가 달라 기준점이 어긋나므로, 덮개 자신의 화면 위치를 빼서 같은 자리에 놓는다.
                // offset은 그리는 위치만 옮겨 확인 창이 원래 자리를 가리키므로 position으로 실제 위치를 옮긴다
                let origin = proxy.frame(in: .global).origin
                let r = rect ?? CGRect(x: origin.x, y: origin.y, width: 1, height: 1)
                // 확인 창은 크기를 정한 빈 뷰에 먼저 붙인다(position 뒤에 붙이면 영역 전체를 가리킨다)
                Color.clear
                    .frame(width: r.width, height: r.height)
                    .confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible) { actions } message: { message }
                    .position(x: r.midX - origin.x, y: r.midY - origin.y)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// 입력하는 동안 키보드 바로 위 오른쪽에 내리기 버튼을 둔다. 막대만큼 내용이 올라가 입력 칸을 가리지 않는다.
    /// iOS 26은 Apple이 권한 safeAreaBar(스크롤 가장자리 효과 포함), 이전은 safeAreaInset
    @ViewBuilder
    func keyboardDismissBar(isShown: Bool, dismiss: @escaping () -> Void) -> some View {
        let bar = Group {
            if isShown {
                HStack {
                    Spacer()
                    KeyboardDismissButton(action: dismiss)
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.bottom, 8)
            }
        }
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom) { bar }
        } else {
            safeAreaInset(edge: .bottom) { bar }
        }
    }
}

/// iOS 26 기본 앱처럼 '완료'를 체크 표시 원형 버튼으로 그린다
private struct KeyboardDismissButton: View {
    let action: () -> Void

    var body: some View {
        let button = Button(action: action) {
            Image(systemName: "checkmark").font(.body.weight(.semibold))
        }
        .controlSize(.large)
        .buttonBorderShape(.circle)
        .tint(Theme.prominent)
        .accessibilityLabel(Text("키보드 내리기"))
        if #available(iOS 26.0, *) {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }
}

extension SubscriptionCard {
    /// 나눠 내면 결제되는 금액과 내 몫을 함께 쓴다("₩17,000 중 내 몫 ₩4,250"). 알림 본문도 같은 문구를 쓴다
    static func priceLabel(_ price: String?, share: String?) -> String? {
        guard let price, let share else { return price }
        return String(localized: "\(price) 중 내 몫 \(share)")
    }
}
