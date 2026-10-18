import PhotosUI
import SwiftData
import SwiftUI
import TrialKit

struct SubscriptionListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Query(sort: \Subscription.date) private var subscriptions: [Subscription]

    @State private var editing: Draft?
    @State private var imported: ImportedDrafts?
    @State private var showingPresets = false
    @State private var showingBackTapGuide = false
    @State private var showingPhotoPicker = false
    @State private var photo: PhotosPickerItem?
    @State private var importFailed = false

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
            .navigationTitle(Date.now.formatted(.dateTime.month().day().weekday(.wide)))
            // 스크롤하면 위쪽 바가 바탕과 같은 색이 되게 해 따로 떠 보이지 않게 한다
            .toolbarBackground(Theme.canvas, for: .navigationBar)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .overlay {
                if subscriptions.isEmpty {
                    EmptyStateView(importScreenshot: { showingPhotoPicker = true },
                                   showBackTap: { showingBackTapGuide = true },
                                   enterManually: { editing = Draft() })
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
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        // 메뉴 안의 PhotosPicker는 메뉴가 닫히면서 함께 사라져 열리지 않는다. 버튼으로 띄운다.
                        Button("스크린샷에서 가져오기", systemImage: "text.viewfinder") { showingPhotoPicker = true }
                        Button("서비스 목록에서 고르기", systemImage: "list.bullet") { showingPresets = true }
                        Button("직접 입력", systemImage: "square.and.pencil") { editing = Draft() }
                        Divider()
                        Button("뒷면 탭으로 등록하는 방법", systemImage: "hand.tap") { showingBackTapGuide = true }
                    } label: {
                        Label("추가", systemImage: "plus")
                    }
                }
            }
            .photosPicker(isPresented: $showingPhotoPicker, selection: $photo, matching: .images)
            .sheet(item: $editing) { SubscriptionEditView(draft: $0) }
            .sheet(item: $imported) { ImportFlowView(drafts: $0.drafts) }
            .sheet(isPresented: $showingBackTapGuide) { BackTapGuideView() }
            .sheet(isPresented: $showingPresets) {
                PresetPicker { name in
                    var draft = Draft()
                    draft.serviceName = name
                    editing = draft
                }
            }
            .alert("이미지를 읽지 못했어요", isPresented: $importFailed) {} message: {
                Text("다른 스크린샷을 고르거나 직접 입력해 주세요.")
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task { await importScreenshot(item) }
            }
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

    private func importScreenshot(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw TextRecognizer.Failure.unreadableImage }
            let lines = try await Task.detached { try TextRecognizer.recognize(imageData: data) }.value
            imported = ImportedDrafts(drafts: await Draft.imported(from: lines))
        } catch {
            importFailed = true
        }
    }
}

private struct ImportedDrafts: Identifiable {
    let id = UUID()
    let drafts: [Draft]
}

private struct PresetPicker: View {
    @Environment(\.dismiss) private var dismiss
    let select: (String) -> Void

    var body: some View {
        NavigationStack {
            List(Presets.services(), id: \.self) { name in
                Button(name) {
                    dismiss()
                    select(name)
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle("서비스 고르기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
            }
        }
    }
}
