import SwiftData
import SwiftUI
import TrialKit

/// 저장 전 편집 중인 값. 스크린샷·프리셋·직접 입력이 모두 이 형태로 편집 화면에 들어온다.
struct Draft: Identifiable {
    let id = UUID()
    var serviceName = ""
    var kind: Subscription.Kind = .trial
    var cycle: Subscription.Cycle = .monthly
    var date = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
    var priceText = ""
    var store: Subscription.Store = .web
    var dateCandidates: [Date] = []
    var priceCandidates: [String] = []
    var existing: Subscription?

    init() {}

    init(_ subscription: Subscription) {
        serviceName = subscription.serviceName
        kind = subscription.kind
        cycle = subscription.cycle ?? .monthly
        date = subscription.date
        priceText = subscription.priceText ?? ""
        store = subscription.store
        existing = subscription
    }

    init?(_ detected: DetectedSubscription) {
        guard detected.kind != .expired, let date = Calendar.current.date(from: detected.date) else { return nil }
        serviceName = detected.service
        kind = detected.kind == .trial ? .trial : .renewal
        self.date = date
        priceText = detected.price ?? ""
        store = .appStore
    }
}

struct SubscriptionEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State var draft: Draft

    var body: some View {
        NavigationStack {
            Form {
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

                Section {
                    DatePicker(draft.kind == .trial ? "유료 전환일" : "갱신일",
                               selection: $draft.date, displayedComponents: .date)
                    if !draft.dateCandidates.isEmpty {
                        CandidateChips(items: draft.dateCandidates, label: { $0.formatted(date: .abbreviated, time: .omitted) }) {
                            draft.date = $0
                        }
                    }
                } footer: {
                    Text("해지 마감: \(Subscription.deadline(for: draft.date).formatted(date: .long, time: .omitted)). Apple은 종료 24시간 전까지 해지하라고 안내해요.")
                }

                Section("금액") {
                    TextField("금액 (선택)", text: $draft.priceText)
                    if !draft.priceCandidates.isEmpty {
                        CandidateChips(items: draft.priceCandidates, label: { $0 }) { draft.priceText = $0 }
                    }
                }
            }
            .navigationTitle(draft.existing == nil ? "구독 추가" : "구독 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .disabled(draft.serviceName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let name = draft.serviceName.trimmingCharacters(in: .whitespaces)
        let price = draft.priceText.isEmpty ? nil : draft.priceText
        let cycle = draft.kind == .renewal ? draft.cycle : nil
        if let s = draft.existing {
            s.serviceName = name
            s.kind = draft.kind
            s.cycle = cycle
            s.date = draft.date
            s.priceText = price
            s.store = draft.store
        } else {
            modelContext.insert(Subscription(serviceName: name, kind: draft.kind, cycle: cycle,
                                             date: draft.date, priceText: price, store: draft.store))
        }
        dismiss()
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
