import SwiftData
import SwiftUI

/// 가져온 초안이 하나면 바로 편집하고, 여러 개(Apple 구독 목록 화면 등)면 골라서 한 번에 등록한다.
struct ImportFlowView: View {
    let drafts: [Draft]
    var onDone: () -> Void = {}
    var onSaved: () -> Void = {}
    var asksNotificationPermission = true
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Draft?
    @State private var picked: Set<UUID>

    init(drafts: [Draft], onDone: @escaping () -> Void = {}, onSaved: @escaping () -> Void = {},
         asksNotificationPermission: Bool = true) {
        self.drafts = drafts
        self.onDone = onDone
        self.onSaved = onSaved
        self.asksNotificationPermission = asksNotificationPermission
        // 서비스명을 못 읽은 항목은 이름 없이 저장되지 않게 처음부터 빼 두고 '편집'으로 넣게 한다
        _picked = State(initialValue: Set(drafts.filter { !$0.serviceName.isEmpty }.map(\.id)))
    }

    var body: some View {
        if let draft = editing ?? (drafts.count == 1 ? drafts.first : nil) {
            SubscriptionEditView(draft: draft, onDone: onDone, onSaved: onSaved,
                                 asksNotificationPermission: asksNotificationPermission)
        } else {
            NavigationStack {
                List {
                    Section {
                        ForEach(drafts) { draft in row(draft) }
                    } footer: {
                        Text("체크한 구독을 한 번에 등록해요. 날짜나 금액을 고치려면 '편집'을 누르세요.")
                    }
                }
                .readableWidth()
                .scrollContentBackground(.hidden)
                .background(AppBackground())
                .navigationTitle("어떤 구독을 등록할까요?")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소", systemImage: "xmark") {
                            dismiss()
                            onDone()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("\(picked.count)개 등록", systemImage: "checkmark") { Task { await saveAll() } }
                            .disabled(picked.isEmpty)
                    }
                }
            }
        }
    }

    private func row(_ draft: Draft) -> some View {
        let isPicked = picked.contains(draft.id)
        return HStack(spacing: Metrics.stack) {
            Button {
                if isPicked { picked.remove(draft.id) } else { picked.insert(draft.id) }
            } label: {
                HStack(spacing: Metrics.stack) {
                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isPicked ? Color.accentColor : Color.secondary)
                    ServiceIcon(name: draft.serviceName)
                    VStack(alignment: .leading, spacing: 2) {
                        if draft.serviceName.isEmpty {
                            Text("서비스 이름 없음").font(.headline).foregroundStyle(.secondary)
                        } else {
                            Text(verbatim: draft.serviceName).font(.headline)
                        }
                        Text(draft.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(draft.serviceName.isEmpty)
            .accessibilityAddTraits(isPicked ? .isSelected : [])

            Button("편집") { editing = draft }
                .buttonStyle(.borderless)
        }
        .listRowBackground(Theme.card)
    }

    private func saveAll() async {
        drafts.filter { picked.contains($0.id) }.forEach { $0.save(in: modelContext) }
        try? modelContext.save()
        if asksNotificationPermission { await Reminders.requestAuthorization() }
        await Reminders.reschedule(modelContext)
        onSaved()
        dismiss()
        onDone()
    }
}
