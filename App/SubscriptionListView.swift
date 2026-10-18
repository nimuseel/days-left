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
                        VStack(alignment: .leading, spacing: 14) {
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
                        .padding(12)
                        .background(Theme.glow, in: .rect(cornerRadius: 24))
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
            .navigationTitle("며칠남았지?")
            // 스크롤하면 위쪽 바가 바탕과 같은 색이 되게 해 따로 떠 보이지 않게 한다
            .toolbarBackground(Theme.canvas, for: .navigationBar)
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
                // 앱별 언어는 iOS 설정 › Trial Alarm › 언어에서 바꾼다. 앱 안에서 바꾸면 알림·단축어·공유 확장과 언어가 섞인다.
                ToolbarItem(placement: .topBarLeading) {
                    Button("언어", systemImage: "globe") {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    }
                }
                // 등록 기능은 하단 탭으로 옮기고, 여기에는 뒷면 탭 안내만 둔다
                ToolbarItem(placement: .topBarTrailing) {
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

    private func sectionHeader(_ title: Text) -> some View {
        title.font(.title3.bold())
            .accessibilityAddTraits(.isHeader)
            .listRowInsets(EdgeInsets(top: 18, leading: 20, bottom: 2, trailing: 20))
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
