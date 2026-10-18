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
                // 결제 경로마다 마감이 달라 갱신일이 아니라 마감일 순으로 정렬한다
                let active = subscriptions.filter { $0.status != .cancelled }.sorted { $0.deadline < $1.deadline }
                let soon = active.filter { Subscription.daysLeft(until: $0.deadline) <= 7 }
                let later = active.filter { Subscription.daysLeft(until: $0.deadline) > 7 }
                let cancelled = subscriptions.filter { $0.status == .cancelled }

                if let next = active.first(where: { Subscription.daysLeft(until: $0.deadline) >= 0 }) {
                    Button { editing = Draft(next) } label: { NextDeadlineCard(subscription: next) }
                        .buttonStyle(.plain)
                        .cardRow()
                }
                section("곧 마감", soon)
                section("예정", later)
                section("해지함", cancelled)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .overlay {
                if subscriptions.isEmpty {
                    EmptyStateView(importScreenshot: { showingPhotoPicker = true },
                                   showBackTap: { showingBackTapGuide = true },
                                   enterManually: { editing = Draft() })
                        .background(Color(.systemGroupedBackground))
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

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, _ items: [Subscription]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { row($0) }
            } header: {
                Text(title).font(.headline).foregroundStyle(.primary).textCase(nil)
            }
        }
    }

    private func row(_ s: Subscription) -> some View {
        Button { editing = Draft(s) } label: { SubscriptionCard(s) }
        .buttonStyle(.plain)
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
