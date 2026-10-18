import SwiftData
import SwiftUI
import TrialKit

struct SubscriptionListView: View {
    /// 빈 화면의 등록 버튼이 해당 탭으로 이동한다
    let goTo: (AppTab) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Query(sort: \Subscription.date) private var subscriptions: [Subscription]

    @State private var editing: Draft?
    @State private var showingBackTapGuide = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    let active = subscriptions.filter { $0.status != .cancelled }
                    let groups = DayGroup.make(active)
                    let today = groups.first { $0.id == 0 }?.items.count ?? 0
                    let cancelled = subscriptions.filter { $0.status == .cancelled }

                    if !subscriptions.isEmpty {
                        // 색은 고정 배경이 아니라 함께 스크롤되는 "오늘" 패널에 둔다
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
                        .background(Theme.glow, in: .rect(cornerRadius: Metrics.panelRadius))
                        .cardRow()

                        if today == 0 {
                            ClearTodayCard(next: active.filter { Subscription.daysLeft(until: $0.deadline) > 0 }
                                .min { $0.deadline < $1.deadline })
                                .cardRow()
                        }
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
            }
            // 큰 제목 대신 왼쪽 위 워드마크(Toss·Structured처럼 내용이 머리 역할을 하게 한다)
            .navigationBarTitleDisplayMode(.inline)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .overlay {
                if subscriptions.isEmpty {
                    EmptyStateView(importScreenshot: { goTo(.screenshot) },
                                   showBackTap: { showingBackTapGuide = true },
                                   enterManually: { goTo(.manual) })
                        .background(AppBackground())
                }
            }
            .toolbar {
                wordmark
                ToolbarItemGroup(placement: .topBarTrailing) {
                    // 앱별 언어는 iOS 설정 › 앱 › 언어에서 바꾼다. 앱 안에서 바꾸면 알림·단축어·공유 확장과 언어가 섞인다.
                    Button("언어", systemImage: "globe") {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    }
                    Button("뒷면 탭으로 등록하는 방법", systemImage: "questionmark.circle") { showingBackTapGuide = true }
                }
            }
            .sheet(item: $editing) { SubscriptionEditView(draft: $0) }
            .sheet(isPresented: $showingBackTapGuide) { BackTapGuideView() }
            #if DEBUG
            // 화면 확인·스토어 스크린샷용: `-editFirst` 인자로 실행하면 첫 구독의 편집 화면을 연다
            .task {
                if CommandLine.arguments.contains("-editFirst"), let first = subscriptions.first { editing = Draft(first) }
            }
            #endif
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // 공유 확장이 같은 저장소에 쓴 내용을 다시 읽고 알림을 맞춘다
                modelContext.rollback()
                Task { await Reminders.reschedule(modelContext) }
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

    private func row(_ s: Subscription) -> some View {
        TimelineRow(subscription: s, edit: { editing = Draft(s) }, cancel: { openURL(Reminders.cancelURL(for: s)) })
        .cardRow()
        .swipeActions {
            Button("삭제", role: .destructive) { update { modelContext.delete(s) } }
            if s.status != .cancelled {
                Button("해지 완료") { update { s.status = .cancelled } }.tint(.green)
            }
        }
    }

    private func update(_ change: () -> Void) {
        change()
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
