import SwiftData
import SwiftUI
import TipKit
import DaysLeftKit
import UserNotifications

struct SubscriptionListView: View {
    /// 빈 화면의 등록 버튼이 해당 탭으로 이동한다
    let goTo: (AppTab) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Query(sort: \Subscription.date) private var subscriptions: [Subscription]

    @State private var editing: Draft?
    /// 단축어가 보낸 요청은 한 번만 연다(화면이 다시 나타나도 같은 요청으로 또 열지 않게)
    @State private var handledRequest: UUID?
    @AppStorage("homeMode") private var mode = HomeMode.timeline
    @AppStorage("homeListSort") private var listSort = ListSort.deadline
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var calendarMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: .now))!
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false
    @State private var showingSettings = false
    @State private var showingSpending = false
    @AppStorage("totalPeriod") private var totalPeriod = Price.Period.month
    private let spendingTip = SpendingTip()
    @State private var notificationStatus: UNAuthorizationStatus?
    @State private var pendingDelete: Subscription?
    @State private var anchors = AnchorFrames()
    /// 해지 페이지에서 돌아왔을 때 "해지하셨나요?"를 물을 구독
    @State private var cancelCheck: Subscription?

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    let active = subscriptions.filter { $0.status != .cancelled }
                    let cancelled = subscriptions.filter { $0.status == .cancelled }

                    if !subscriptions.isEmpty {
                        // 알림이 꺼져 있으면 알려 주지 않는 한 사용자는 알림이 올 거라 믿는다
                        if notificationStatus == .denied {
                            NotificationsOffBanner {
                                openURL(URL(string: UIApplication.openSettingsURLString)!)
                            }
                            .cardRow()
                        }

                        Picker("보기", selection: $mode) {
                            Text("타임라인").tag(HomeMode.timeline)
                            Text("캘린더").tag(HomeMode.calendar)
                            Text("목록").tag(HomeMode.list)
                        }
                        .pickerStyle(.segmented)
                        .cardRow()

                        if active.contains(where: { $0.kind == .renewal }) {
                            TotalCards(subscriptions: active, period: $totalPeriod) {
                                showingSpending = true
                                spendingTip.invalidate(reason: .actionPerformed)
                            }
                            .cardRow()
                            // 1.0.0부터 쓰던 사용자는 온보딩을 다시 보지 않아, 카드를 누를 수 있다는 걸 한 번 알려 준다
                            TipView(spendingTip, arrowEdge: .top)
                                .tipBackground(Theme.card)
                                .cardRow()
                        }

                        switch mode {
                        case .timeline: timeline(active: active, cancelled: cancelled, proxy: proxy)
                        case .calendar: calendarView(active: active)
                        case .list: listView(active: active, cancelled: cancelled)
                        }
                    }
                }
                // 확인 창은 지우려는 항목 자리에서 띄운다. 화면 전체에 붙이면 iOS 26에서 엉뚱한 곳에 뜨고,
                // 항목에 붙이면 밀기 버튼이 닫히며 항목이 다시 그려질 때 함께 닫힌다
                .confirmationDialog(Text("'\(pendingDelete?.serviceName ?? "")'을(를) 삭제할까요?"),
                                    isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                                    anchor: pendingDelete.flatMap { anchors.frames[$0.uuid] }) {
                    if let s = pendingDelete {
                        Button("삭제", role: .destructive) { update { modelContext.delete(s) } }
                    }
                } message: {
                    Text("알림도 함께 사라져요.")
                }
            }
            // 큰 제목 대신 왼쪽 위 워드마크(Toss·Structured처럼 내용이 머리 역할을 하게 한다)
            .navigationBarTitleDisplayMode(.inline)
            .listStyle(.plain)
            .readableWidth()
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .overlay {
                if subscriptions.isEmpty {
                    EmptyStateView(importScreenshot: { goTo(.screenshot) }, enterManually: { goTo(.manual) })
                        .background(AppBackground())
                }
            }
            .toolbar {
                wordmark
                // 뒷면 탭 안내는 스크린샷 탭과 설정에만 둔다(여기저기 있으면 오히려 산만하다)
                ToolbarItem(placement: .topBarTrailing) {
                    Button("설정", systemImage: "gearshape") { showingSettings = true }
                }
            }
            .sheet(item: $editing) { SubscriptionEditView(draft: $0) }
            .onChange(of: AppRouter.shared.request, initial: true) { _, request in
                guard let request, request.id != handledRequest else { return }
                handledRequest = request.id
                if let id = request.subscription, let s = subscriptions.first(where: { $0.uuid == id }) { editing = Draft(s) }
                if request.showsSpending { showingSpending = true }
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingSpending) { SpendingView(subscriptions: subscriptions, period: totalPeriod) }
            .alert(Text("'\(cancelCheck?.serviceName ?? "")' 해지하셨나요?"),
                   isPresented: Binding(get: { cancelCheck != nil }, set: { if !$0 { cancelCheck = nil } }),
                   presenting: cancelCheck) { s in
                Button("해지 완료로 표시") { update { s.status = .cancelled } }
                Button("아직이요", role: .cancel) {}
            } message: { _ in
                Text("해지 완료로 표시하면 더 이상 알림을 보내지 않아요.")
            }
            .task { await refresh() }
            #if DEBUG
            // 화면 확인·스토어 스크린샷용: `-editFirst` 인자로 실행하면 첫 구독의 편집 화면을 연다
            .task {
                if CommandLine.arguments.contains("-editFirst"), let first = subscriptions.first { editing = Draft(first) }
                if CommandLine.arguments.contains("-settings") { showingSettings = true }
                if CommandLine.arguments.contains("-spending") { showingSpending = true }
                // `-testSamples add|remove`: 설정의 디버그 버튼과 같은 동작(시뮬레이터 확인용)
                switch UserDefaults.standard.string(forKey: "testSamples") {
                case "add": DeviceTestSamples.add(modelContext)
                case "remove": DeviceTestSamples.remove(modelContext)
                default: break
                }
            }
            #endif
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // 공유 확장이 같은 저장소에 쓴 내용을 다시 읽고 알림을 맞춘다
                modelContext.rollback()
                Task { await refresh() }
            }
        }
    }

    /// iOS 26은 툴바 항목마다 유리 캡슐을 씌우므로, 로고처럼 보이도록 워드마크에서는 뺀다
    @ToolbarContentBuilder
    private var wordmark: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) { AppWordmark() }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { AppWordmark() }
        }
    }

    private func sectionHeader(_ title: Text) -> some View {
        title.font(.title3.bold())
            .accessibilityAddTraits(.isHeader)
            .listRowInsets(EdgeInsets(top: Metrics.stack + 6, leading: Metrics.screenMargin + 4, bottom: 2, trailing: Metrics.screenMargin + 4))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// 앱을 열거나 돌아올 때: 알림 권한 확인(뒷면 탭·공유 창으로 먼저 등록하면 권한을 물을 기회가 없었다),
    /// 해지 페이지에서 돌아왔는지 확인, 알림 다시 걸기(마감 지난 갱신 이월 포함)
    private func refresh() async {
        var status = await Reminders.authorizationStatus()
        // 온보딩 중에는 온보딩의 알림 단계에서 이유를 보여 주고 묻는다
        var shouldAsk = onboardingDone && status == .notDetermined && !subscriptions.isEmpty
        #if DEBUG
        // 샘플 데이터로 화면·스토어 스크린샷을 찍을 때는 권한 창이 화면을 가리지 않게 한다
        if CommandLine.arguments.contains("-seedSamples") { shouldAsk = false }
        #endif
        if shouldAsk {
            await Reminders.requestAuthorization()
            status = await Reminders.authorizationStatus()
        }
        notificationStatus = status
        if let id = Reminders.takePendingCancelCheck(),
           let s = subscriptions.first(where: { $0.uuid == id }), s.status != .cancelled {
            cancelCheck = s
        }
        await Reminders.reschedule(modelContext)
    }

    // MARK: - 보기 1: 타임라인(오늘 패널 + 마감일별)

    @ViewBuilder
    private func timeline(active: [Subscription], cancelled: [Subscription], proxy: ScrollViewProxy) -> some View {
        let groups = DayGroup.make(active)
        let today = groups.first { $0.id == 0 }?.items.count ?? 0

        VStack(alignment: .leading, spacing: Metrics.stack) {
            Group {
                if today > 0 {
                    Text("오늘 해지할 구독 \(today)개").foregroundStyle(Theme.urgent)
                } else {
                    Text("이번 주 마감 \(groups.filter { (0...6).contains($0.id) }.reduce(0) { $0 + $1.items.count })개")
                        .foregroundStyle(Theme.dim)
                }
            }
            .font(.title3.weight(.bold))
            .padding(.horizontal, 6)

            WeekStrip(subscriptions: active) { day in
                withAnimation { proxy.scrollTo(day, anchor: .top) }
            }
        }
        .padding(Metrics.stack)
        .cardStyle(cornerRadius: Metrics.panelRadius)
        .cardRow()

        if today == 0 {
            ClearTodayCard(next: active.filter { Subscription.daysLeft(until: $0.deadline) > 0 }
                .min { $0.deadline < $1.deadline })
                .cardRow()
        }

        // 구역 제목은 iOS가 작고 흐리게 바꾸므로 일반 행으로 둔다
        ForEach(groups) { group in
            sectionHeader(group.title).id(group.id)
            ForEach(group.items) { row($0) }
        }
        if !cancelled.isEmpty {
            sectionHeader(Text("해지함"))
            ForEach(cancelled) { row($0) }
        }
    }

    // MARK: - 보기 2: 캘린더(월 달력 + 고른 날의 마감)

    @ViewBuilder
    private func calendarView(active: [Subscription]) -> some View {
        MonthCalendar(subscriptions: active, month: $calendarMonth, selected: $selectedDay)
            .cardRow()

        let items = active.filter { Calendar.current.isDate($0.deadline, inSameDayAs: selectedDay) }
        sectionHeader(Text(selectedDay.formatted(.dateTime.month().day().weekday(.wide))))
        if items.isEmpty {
            Text("이 날은 해지 마감이 없어요")
                .foregroundStyle(.secondary)
                .listRowInsets(EdgeInsets(top: 4, leading: Metrics.screenMargin + 4, bottom: 4, trailing: Metrics.screenMargin + 4))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            ForEach(items) { row($0, alwaysShowsCountdown: true) }
        }
    }

    // MARK: - 보기 3: 목록(전체, 정렬)

    @ViewBuilder
    private func listView(active: [Subscription], cancelled: [Subscription]) -> some View {
        let sorted = switch listSort {
        case .deadline: active.sorted { $0.deadline < $1.deadline }
        case .name: active.sorted { $0.serviceName.localizedStandardCompare($1.serviceName) == .orderedAscending }
        }
        // 큰 글자에서는 제목과 정렬 메뉴가 겹치므로 세로로 쌓는다
        let header = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout())
        header {
            Text("진행 중 \(active.count)개").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Picker("정렬", selection: $listSort) {
                Text("마감 가까운 순").tag(ListSort.deadline)
                Text("이름순").tag(ListSort.name)
            }
            .pickerStyle(.menu)
            .labelsHidden()
        }
        .listRowInsets(EdgeInsets(top: Metrics.stack, leading: Metrics.screenMargin + 4, bottom: 2, trailing: Metrics.screenMargin))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)

        ForEach(sorted) { row($0, alwaysShowsCountdown: true, showsActions: false) }
        if !cancelled.isEmpty {
            sectionHeader(Text("해지함"))
            ForEach(cancelled) { row($0, alwaysShowsCountdown: true, showsActions: false) }
        }
    }

    private func row(_ s: Subscription, alwaysShowsCountdown: Bool = false, showsActions: Bool = true) -> some View {
        TimelineRow(subscription: s,
                    edit: { editing = Draft(s) },
                    cancel: { openURL(Reminders.cancelLink(for: s)) },
                    resolveTrial: { cancelled in
                        if cancelled {
                            update { s.status = .cancelled }
                        } else {
                            // 유료로 전환됐으면 정기 갱신으로 바꾸고, 주기·금액을 확인하도록 편집 화면을 연다
                            update {
                                s.kind = .renewal
                                s.cycle = .monthly
                            }
                            editing = Draft(s)
                        }
                    },
                    alwaysShowsCountdown: alwaysShowsCountdown,
                    showsActions: showsActions)
        .recordAnchor(s.uuid, in: anchors)
        .cardRow()
        .swipeActions {
            // 실수로 지우지 않도록 확인을 거친다. role: .destructive면 확인 전에 칸이 사라졌다 돌아오며 깜빡이므로 색만 입힌다
            Button("삭제") { pendingDelete = s }.tint(.red)
            if s.status != .cancelled {
                Button("해지 완료") { update { s.status = .cancelled } }.tint(.green)
            }
        }
    }

    private func update(_ change: () -> Void) {
        withAnimation { change() }
        try? modelContext.save()
        Task { await Reminders.reschedule(modelContext) }
    }
}

/// 오늘 탭 왼쪽 위의 앱 아이콘 + 이름(tools/make-icon.swift --mark로 만든 AppMark)
private struct AppWordmark: View {
    @ScaledMetric(relativeTo: .headline) private var iconSize = 28.0

    var body: some View {
        HStack(spacing: 8) {
            Image("AppMark")
                .resizable()
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
            Text("며칠남았지?").font(.headline.weight(.bold))
        }
        // 툴바는 왼쪽 항목에 최소 폭만 줘서 글자가 잘리므로 제 크기를 유지한다
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// 알림 권한이 꺼져 있을 때 오늘 탭 맨 위에 보여 준다
private struct NotificationsOffBanner: View {
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: Metrics.stack) {
            Image(systemName: "bell.slash.fill")
                .font(.title3)
                .foregroundStyle(Theme.urgent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("알림이 꺼져 있어요").font(.headline)
                Text("마감 전에 알려 드리려면 알림을 켜 주세요.").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button("설정 열기", action: openSettings)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(Metrics.cardPadding)
        .cardStyle()
    }
}

/// 진행 중인 정기 갱신의 월 구독료. 환율 없이 통화별로 따로 더한다(₩45,800 + $20.00)
/// 구독료 카드. 옆으로 밀면 하루·한 달·1년으로 바뀌고(점으로 위치 표시), 누르면 그 단위로 분야별 지출을 연다.
/// 누르기와 밀기는 다른 동작이라 카드 안에 따로 버튼을 두지 않는다
private struct TotalCards: View {
    let subscriptions: [Subscription]
    @Binding var period: Price.Period
    let open: () -> Void
    @State private var page: Price.Period?

    var body: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: Metrics.stack) {
                    ForEach(Price.Period.allCases, id: \.self) { p in
                        Button(action: open) {
                            TotalCard(title: p.title, total: Price.totals(subscriptions, per: p))
                        }
                        .buttonStyle(.plain)
                        .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $page)

            HStack(spacing: 6) {
                ForEach(Price.Period.allCases, id: \.self) { p in
                    Circle().fill(p == period ? Color.primary.opacity(0.7) : Color.primary.opacity(0.2)).frame(width: 6, height: 6)
                }
            }
        }
        .onAppear { page = period }
        .onChange(of: page) { _, new in if let new { period = new } }
        // VoiceOver: 카드 하나로 읽고 위아래로 쓸어 단위를 바꾼다
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(period.title))
        .accessibilityValue(Text(verbatim: TotalCard.amountText(Price.totals(subscriptions, per: period))))
        .accessibilityHint("분야별 지출을 봅니다")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityAdjustableAction(adjust)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        let step = direction == .increment ? 1 : -1
        guard let next = Price.Period(rawValue: period.rawValue + step) else { return }
        withAnimation { page = next }
    }
}

private struct TotalCard: View {
    let title: LocalizedStringResource
    let total: (sums: [(currency: String, amount: Decimal)], missing: Int)

    static func amountText(_ total: (sums: [(currency: String, amount: Decimal)], missing: Int)) -> String {
        total.sums.map { $0.amount.formatted(.currency(code: $0.currency)) }.joined(separator: " + ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            if total.sums.isEmpty {
                Text("금액을 입력하면 합계를 보여 드려요").font(.headline)
            } else {
                Text(verbatim: Self.amountText(total))
                    .font(.title2.weight(.bold).monospacedDigit())
            }
            if total.missing > 0 {
                Text("금액 미입력 \(total.missing)개").font(.footnote).foregroundStyle(Theme.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Metrics.cardPadding)
        .cardStyle()
    }
}

/// 목록 보기 정렬
enum ListSort: String {
    case deadline, name
}

/// 월 구독료 카드 아래에 한 번 뜨는 안내. 카드를 누르거나 닫으면 다시 뜨지 않는다
struct SpendingTip: Tip {
    var title: Text { Text("분야별 지출 보기") }
    var message: Text? { Text("카드를 누르면 어디에 얼마나 쓰는지 차트로 보여 줘요.") }
    var image: Image? { Image(systemName: "chart.pie.fill") }
}
