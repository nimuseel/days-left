import PhotosUI
import SwiftData
import SwiftUI
import TrialKit

struct SubscriptionListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Subscription.date) private var subscriptions: [Subscription]

    @State private var editing: Draft?
    @State private var choices: [Draft] = []
    @State private var showingPresets = false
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
                                           description: Text("설정 › 구독 화면을 캡처해 가져오거나 직접 입력하세요."))
                }
            }
            .navigationTitle("Trial Alarm")
            .toolbar {
                Menu {
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("스크린샷에서 가져오기", systemImage: "text.viewfinder")
                    }
                    Button("서비스 목록에서 고르기", systemImage: "list.bullet") { showingPresets = true }
                    Button("직접 입력", systemImage: "square.and.pencil") { editing = Draft() }
                } label: {
                    Label("추가", systemImage: "plus")
                }
            }
            .sheet(item: $editing) { SubscriptionEditView(draft: $0) }
            .sheet(isPresented: $showingPresets) {
                PresetPicker { name in
                    var draft = Draft()
                    draft.serviceName = name
                    editing = draft
                }
            }
            .confirmationDialog("어떤 구독을 등록할까요?", isPresented: .constant(!choices.isEmpty), titleVisibility: .visible) {
                ForEach(choices) { choice in
                    Button("\(choice.serviceName) · \(choice.date.formatted(date: .abbreviated, time: .omitted))") {
                        choices = []
                        editing = choice
                    }
                }
                Button("취소", role: .cancel) { choices = [] }
            }
            .alert("이미지를 읽지 못했어요", isPresented: $importFailed) {} message: {
                Text("다른 스크린샷을 고르거나 직접 입력해 주세요.")
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task { await importScreenshot(item) }
            }
        }
    }

    private func row(_ s: Subscription) -> some View {
        Button { editing = Draft(s) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.serviceName).font(.headline)
                    Text("\(s.kind == .trial ? "체험 종료" : "갱신") \(s.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                DaysLeft(deadline: s.deadline)
            }
        }
        .foregroundStyle(.primary)
        .swipeActions {
            Button("삭제", role: .destructive) { modelContext.delete(s) }
            if s.status != .cancelled {
                Button("해지 완료") { s.status = .cancelled }.tint(.green)
            }
        }
    }

    /// Apple 구독 화면이면 항목을 그대로 쓰고, 형식을 모르면 날짜·금액 후보만 넘긴다.
    private func importScreenshot(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw TextRecognizer.Failure.unreadableImage }
            let lines = try await Task.detached { try TextRecognizer.recognize(imageData: data) }.value
            let drafts = TrialParser.parseAppleSubscriptions(lines).compactMap(Draft.init)
            if drafts.count == 1 {
                editing = drafts[0]
            } else if drafts.count > 1 {
                choices = drafts
            } else {
                let found = TrialParser.candidates(lines)
                var draft = Draft()
                draft.dateCandidates = found.dates.compactMap { Calendar.current.date(from: $0) }
                draft.priceCandidates = found.prices
                if let first = draft.dateCandidates.first { draft.date = first }
                editing = draft
            }
        } catch {
            importFailed = true
        }
    }
}

private struct DaysLeft: View {
    let deadline: Date

    var body: some View {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: deadline).day ?? 0
        Group {
            if days < 0 {
                Text("마감 지남").foregroundStyle(.secondary)
            } else {
                Text(days == 0 ? "오늘 마감" : "D-\(days)")
                    .foregroundStyle(days <= 3 ? .red : .primary)
                    .accessibilityLabel(days == 0 ? "오늘 마감" : "마감까지 \(days)일")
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
