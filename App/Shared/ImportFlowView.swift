import SwiftUI

/// 가져온 초안이 하나면 바로 편집, 여러 개면 먼저 고르게 한다.
struct ImportFlowView: View {
    let drafts: [Draft]
    var onDone: () -> Void = {}
    var onSaved: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Draft?

    var body: some View {
        if let draft = selected ?? (drafts.count == 1 ? drafts.first : nil) {
            SubscriptionEditView(draft: draft, onDone: onDone, onSaved: onSaved)
        } else {
            NavigationStack {
                List(drafts) { draft in
                    Button { selected = draft } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(draft.serviceName).font(.headline)
                            Text(draft.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .listRowBackground(Theme.card)
                }
                .scrollContentBackground(.hidden)
                .background(AppBackground())
                .navigationTitle("어떤 구독을 등록할까요?")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소") {
                            dismiss()
                            onDone()
                        }
                    }
                }
            }
        }
    }
}
