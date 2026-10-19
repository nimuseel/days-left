import SwiftUI
import TrialKit

/// 오늘 탭 위쪽 보기 전환
enum HomeMode: String, CaseIterable {
    case timeline, calendar, list
}

/// 월 달력. 마감이 있는 날에 긴급도 색 점을 찍고, 날짜를 고르면 그날 마감을 아래에 보여 준다(해지 마감일 기준).
struct MonthCalendar: View {
    let subscriptions: [Subscription]
    @Binding var month: Date
    @Binding var selected: Date

    /// 넘기는 방향(다음 달이면 오른쪽에서 밀려 들어온다)
    @State private var forward = true

    private var calendar: Calendar { .current }

    var body: some View {
        let byDay = Dictionary(grouping: subscriptions) { calendar.startOfDay(for: $0.deadline) }
        VStack(spacing: Metrics.stack) {
            HStack {
                Button("이전 달", systemImage: "chevron.left") { shift(-1) }
                    .labelStyle(.iconOnly)
                Spacer()
                Text(month.formatted(.dateTime.year().month(.wide)))
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("다음 달", systemImage: "chevron.right") { shift(1) }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .font(.headline)
            .frame(minHeight: 44)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: columns, spacing: 4) {
                // 영어는 "S M T W T F S"처럼 글자가 겹쳐 글자를 식별자로 쓸 수 없다
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.caption.weight(.semibold)).foregroundStyle(Theme.dim)
                        .accessibilityHidden(true)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        cell(day, items: byDay[day] ?? [])
                    } else {
                        Color.clear.frame(height: 48)
                    }
                }
            }
            .id(month)
            .transition(.push(from: forward ? .trailing : .leading))
        }
        .clipped()
        .contentShape(.rect)
        // 좌우로 밀어 달을 넘긴다. 세로 스크롤과 날짜 누르기를 막지 않도록 함께 받는다(버튼으로도 넘길 수 있다)
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                let dx = value.translation.width
                guard abs(dx) > 50, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                shift(dx < 0 ? 1 : -1)
            }
        )
        .padding(Metrics.stack)
        // 세이지 판(Glow) 위에서는 흐린 숫자가 탁해 보여, 구독 카드와 같은 중립 바탕 + 테두리로 둔다
        .cardStyle(cornerRadius: Metrics.panelRadius)
    }

    private func cell(_ day: Date, items: [Subscription]) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let isToday = calendar.isDateInToday(day)
        return Button { selected = day } label: {
            VStack(spacing: 4) {
                Text(verbatim: String(calendar.component(.day, from: day)))
                    .font(.system(.body, design: .rounded, weight: isToday || !items.isEmpty ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Theme.onTodayPill : items.isEmpty ? Theme.dim : Color.primary)
                HStack(spacing: 3) {
                    ForEach(items.prefix(3), id: \.uuid) { s in
                        Circle().frame(width: 5, height: 5)
                            .foregroundStyle(isSelected ? Theme.onTodayPill : Theme.urgencyFill(Subscription.daysLeft(until: s.deadline)))
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: Metrics.pillRadius).fill(Theme.todayPill)
                } else if isToday {
                    RoundedRectangle(cornerRadius: Metrics.pillRadius).strokeBorder(Theme.todayPill, lineWidth: 1.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day.formatted(.dateTime.month().day().weekday(.wide))))
        .accessibilityValue(Text("마감 \(items.count)개"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// 그 달의 날짜들. 첫 주의 앞자리는 nil로 비운다(지역별 주 시작 요일을 따른다)
    private var cells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month),
              let first = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) else { return [] }
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let days = range.map { calendar.date(byAdding: .day, value: $0 - 1, to: first)! }
        return Array(repeating: nil, count: lead) + days
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private func shift(_ months: Int) {
        forward = months > 0
        withAnimation(.snappy) { month = calendar.date(byAdding: .month, value: months, to: month)! }
    }
}
