import SwiftData
import SwiftUI
import TrialKit

struct SubscriptionEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State var draft: Draft
    /// 직접 입력 탭처럼 시트가 아닌 곳에 넣으면 취소 버튼을 숨긴다
    var isEmbedded = false
    /// 공유 확장은 dismiss로 닫히지 않으므로 끝났을 때(저장·취소 모두) 따로 알린다
    var onDone: () -> Void = {}
    /// 저장했을 때만 알린다(저장 후 오늘 탭으로 이동)
    var onSaved: () -> Void = {}

    var body: some View {
        NavigationStack {
            Form {
                // 입력하는 대로 목록에 보일 카드를 미리 보여 준다
                SubscriptionCard(name: draft.serviceName, kind: draft.kind,
                                 cycle: draft.kind == .renewal ? draft.cycle : nil, store: draft.store,
                                 date: draft.date, price: draft.priceText.isEmpty ? nil : draft.priceText)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                Section {
                    TextField("서비스 이름", text: $draft.serviceName)
                    Picker("종류", selection: $draft.kind) {
                        Text("무료 체험").tag(Subscription.Kind.trial)
                        Text("정기 갱신").tag(Subscription.Kind.renewal)
                    }
                    if draft.kind == .renewal {
                        Picker("주기", selection: $draft.cycle) {
                            Text("월간").tag(Subscription.Cycle.monthly)
                            Text("연간").tag(Subscription.Cycle.yearly)
                        }
                    }
                    Picker("결제 경로", selection: $draft.store) {
                        Text("App Store").tag(Subscription.Store.appStore)
                        Text("웹·카드").tag(Subscription.Store.web)
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    DatePicker(draft.kind == .trial ? LocalizedStringKey("유료 전환일") : LocalizedStringKey("갱신일"),
                               selection: $draft.date, displayedComponents: .date)
                    if !draft.dateCandidates.isEmpty {
                        CandidateChips(items: draft.dateCandidates, label: { $0.formatted(date: .abbreviated, time: .omitted) }) {
                            draft.date = $0
                        }
                    }
                } footer: {
                    let deadline = Subscription.deadline(for: draft.date, store: draft.store).formatted(date: .long, time: .omitted)
                    if draft.store == .appStore {
                        Text("\(deadline)까지 해지하세요. Apple은 종료 24시간 전까지 해지하라고 안내하는데, 화면에는 시각이 나오지 않아 하루 여유를 뒀어요.")
                    } else {
                        Text("\(deadline)까지 해지하세요. 서비스마다 결제 시각이 달라 전날까지 해지하는 게 안전해요.")
                    }
                }
                .listRowBackground(Theme.card)

                Section("금액") {
                    TextField("금액 (선택)", text: $draft.priceText)
                    if !draft.priceCandidates.isEmpty {
                        CandidateChips(items: draft.priceCandidates, label: { $0 }) { draft.priceText = $0 }
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(isEmbedded ? LocalizedStringKey("직접 입력")
                             : draft.existing == nil ? LocalizedStringKey("구독 추가") : LocalizedStringKey("구독 편집"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isEmbedded {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소") { finish() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { Task { await save() } }
                        .disabled(draft.serviceName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() async {
        draft.save(in: modelContext)
        try? modelContext.save()
        await Reminders.requestAuthorization()
        await Reminders.reschedule(modelContext)
        onSaved()
        finish()
    }

    private func finish() {
        dismiss()
        onDone()
    }
}

/// OCR에서 찾은 후보. 탭하면 해당 칸을 채운다.
private struct CandidateChips<Item: Hashable>: View {
    let items: [Item]
    let label: (Item) -> String
    let select: (Item) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("스크린샷에서 찾은 값").font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(items, id: \.self) { item in
                        Button(label(item)) { select(item) }
                            .buttonStyle(.bordered)
                            .accessibilityHint("이 값으로 채웁니다")
                    }
                }
            }
        }
    }
}
