import SwiftUI
import DaysLeftKit

/// 서비스 탭: 지역별 자주 쓰는 웹 결제 서비스 목록. 고르면 이름이 채워진 등록 화면이 열린다.
struct PresetListView: View {
    let onSaved: () -> Void
    /// 온보딩에서는 다음 단계에서 이유를 보여 준 뒤 권한을 묻는다
    var asksNotificationPermission = true

    @State private var query = ""
    @State private var editing: Draft?

    var body: some View {
        NavigationStack {
            List {
                let all = Presets.services()
                let trimmed = query.trimmingCharacters(in: .whitespaces)
                let shown = all.filter { Presets.matches($0, query: trimmed) }

                ForEach(shown, id: \.self) { name in
                    row(name, title: Text(verbatim: name))
                }
                // 목록에 없는 서비스는 검색어 그대로 추가한다
                if !trimmed.isEmpty && !all.contains(where: { $0 == Presets.presetName(for: trimmed) }) {
                    row(trimmed, title: Text("'\(trimmed)' 추가"))
                }
            }
            .readableWidth()
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("서비스")
            .navigationBarTitleDisplayMode(.inline)
            // 기본값은 목록을 당겨야 검색창이 보이므로 항상 보이게 고정한다
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("서비스 이름 검색"))
            .sheet(item: $editing) {
                SubscriptionEditView(draft: $0, onSaved: onSaved, asksNotificationPermission: asksNotificationPermission)
            }
        }
    }

    private func row(_ name: String, title: Text) -> some View {
        Button {
            var draft = Draft()
            draft.serviceName = name
            editing = draft
        } label: {
            HStack(spacing: 12) {
                ServiceIcon(name: name)
                title.font(.headline).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        // 기본 스타일은 List 안에서 글자에 주요 색을 입히므로 plain으로 둔다
        .buttonStyle(.plain)
        .listRowBackground(Theme.card)
    }
}
