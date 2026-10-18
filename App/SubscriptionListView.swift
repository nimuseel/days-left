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
            List {
                let active = subscriptions.filter { $0.status != .cancelled }
                let cancelled = subscriptions.filter { $0.status == .cancelled }
                if !active.isEmpty {
                    Section("진행 중") {
                        ForEach(active) { row($0) }
                    }
                }
                if !cancelled.isEmpty {
                    Section("해지함") {
                        ForEach(cancelled) { row($0) }
                    }
                }
            }
            .overlay {
                if subscriptions.isEmpty {
                    ContentUnavailableView("등록된 구독이 없어요", systemImage: "calendar.badge.clock",
                                           description: Text("설정 › 구독 화면을 캡처해 공유하거나 직접 입력하세요."))
                }
            }
            .navigationTitle("Trial Alarm")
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
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // 공유 확장이 같은 저장소에 쓴 내용을 다시 읽고 알림을 맞춘다
                modelContext.rollback()
                Task { await Reminders.reschedule(modelContext) }
            }
        }
    }

    private func row(_ s: Subscription) -> some View {
        Button { editing = Draft(s) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.serviceName).font(.headline)
                    let date = s.date.formatted(date: .abbreviated, time: .omitted)
                    Group {
                        if s.kind == .trial { Text("체험 종료 \(date)") } else { Text("갱신 \(date)") }
                    }
                    .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                DaysLeft(deadline: s.deadline)
            }
        }
        .foregroundStyle(.primary)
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

private struct DaysLeft: View {
    let deadline: Date

    var body: some View {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: deadline).day ?? 0
        Group {
            if days < 0 {
                Text("마감 지남").foregroundStyle(.secondary)
            } else {
                Group {
                    if days == 0 {
                        Text("오늘까지").accessibilityLabel(Text("오늘까지 해지"))
                    } else {
                        Text("D-\(days)").accessibilityLabel(Text("해지 마감까지 \(days)일"))
                    }
                }
                .foregroundStyle(days <= 3 ? .red : .primary)
            }
        }
        .font(.subheadline.monospacedDigit().weight(.semibold))
    }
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
