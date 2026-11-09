import SwiftUI
import DaysLeftKit

extension ServiceCategory {
    var name: LocalizedStringKey {
        switch self {
        case .video: "영상"
        case .music: "음악"
        case .ai: "AI"
        case .cloud: "클라우드"
        case .education: "교육"
        case .reading: "독서"
        case .shopping: "쇼핑"
        case .delivery: "배달"
        case .productivity: "생산성"
        case .design: "디자인"
        case .gaming: "게임"
        case .fitness: "운동"
        case .wellness: "웰니스"
        case .news: "뉴스"
        case .social: "소셜"
        case .security: "보안"
        case .membership: "멤버십"
        }
    }
}

extension SpendingGroup {
    var name: LocalizedStringKey {
        switch self {
        case .entertainment: "엔터테인먼트"
        case .work: "업무·AI"
        case .living: "쇼핑·생활"
        case .learning: "학습·독서"
        case .health: "건강"
        case .other: "기타"
        }
    }

    var symbol: String {
        switch self {
        case .entertainment: "play.tv.fill"
        case .work: "briefcase.fill"
        case .living: "bag.fill"
        case .learning: "book.fill"
        case .health: "figure.run"
        case .other: "square.grid.2x2.fill"
        }
    }

    var categories: [ServiceCategory] { ServiceCategory.allCases.filter { $0.group == self } }
}

/// 지출 분석 묶음의 색. 사용자가 바꿀 수 있지만 검증한 6색(Theme.chart) 안에서 서로 맞바꾸기만 해서
/// 두 묶음이 같은 색이 되는 일은 없다(SpendingGroup.choosing)
enum ChartColors {
    static let key = "chartColorOrder"
    static let names: [LocalizedStringResource] = ["테라코타", "블루", "머스터드", "베리", "그린", "라벤더"]

    static func color(_ group: SpendingGroup?, stored: String) -> Color {
        group.map { Theme.chart[SpendingGroup.colorOrder(stored)[$0.rawValue]] } ?? Theme.chartUnknown
    }
}

/// 편집 화면의 분야 고르기. 고르지 않으면 이름으로 추측한 분야를 쓴다
struct CategoryPicker: View {
    @Binding var category: ServiceCategory?
    let guess: ServiceCategory?

    var body: some View {
        Picker(selection: $category) {
            Group {
                if let guess { Text("자동 (\(Text(guess.name)))") } else { Text("자동 (미분류)") }
            }
            .tag(ServiceCategory?.none)
            ForEach(SpendingGroup.allCases, id: \.self) { group in
                Section(group.name) {
                    ForEach(group.categories, id: \.self) { c in
                        Label(c.name, systemImage: c.symbol).tag(ServiceCategory?.some(c))
                    }
                }
            }
        } label: {
            Text("분야")
        }
    }
}

/// 지출 분석 묶음 색 바꾸기
struct ChartColorsView: View {
    @AppStorage(ChartColors.key, store: Reminders.defaults) private var stored = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let order = SpendingGroup.colorOrder(stored)
        NavigationStack {
            List {
                Section {
                    ForEach(SpendingGroup.allCases, id: \.self) { group in
                        VStack(alignment: .leading, spacing: Metrics.stack) {
                            Label(group.name, systemImage: group.symbol).font(.headline)
                            HStack {
                                ForEach(Theme.chart.indices, id: \.self) { i in
                                    let chosen = order[group.rawValue] == i
                                    Button {
                                        stored = group.choosing(i, stored: stored)
                                        WidgetLink.reload()  // 지출 위젯 색도 바로 맞춘다
                                    } label: {
                                        Circle().fill(Theme.chart[i])
                                            .frame(width: 32, height: 32)
                                            .overlay { if chosen { Circle().strokeBorder(.primary, lineWidth: 3) } }
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text(ChartColors.names[i]))
                                    .accessibilityAddTraits(chosen ? .isSelected : [])
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } footer: {
                    Text("이미 다른 묶음이 쓰는 색을 고르면 두 묶음의 색이 서로 바뀌어요.")
                }
                .listRowBackground(Theme.card)

                Button("기본 색으로 되돌리기") { stored = ""; WidgetLink.reload() }
                    .disabled(order == Array(Theme.chart.indices))
                    .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("묶음 색")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료", systemImage: "checkmark") { dismiss() } }
            }
        }
    }
}
