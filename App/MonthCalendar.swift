import SwiftUI
import DaysLeftKit

/// 오늘 탭 위쪽 보기 전환
enum HomeMode: String, CaseIterable {
    case timeline, calendar, list
}

/// 월 달력. 마감이 있는 날에 긴급도 색 점을 찍고, 날짜를 고르면 그날 마감을 아래에 보여 준다(해지 마감일 기준).
struct MonthCalendar: View {
    let subscriptions: [Subscription]
    @Binding var month: Date
    @Binding var selected: Date

    /// 가로 스크롤의 현재 페이지(그 달 1일). month와 서로 맞춘다
    @State private var page: Date?

    private var calendar: Calendar { .current }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        let byDay = Dictionary(grouping: subscriptions.filter(\.isAttached)) { calendar.startOfDay(for: $0.deadline) }
        VStack(spacing: Metrics.stack) {
            HStack {
                Button("이전 달", systemImage: "chevron.left") { shift(-1) }
                    .labelStyle(.iconOnly)
                Spacer()
                Text(month.formatted(.dateTime.year().month(.wide)))
                    .font(.title3.bold())
                    .contentTransition(.numericText())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("다음 달", systemImage: "chevron.right") { shift(1) }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .font(.headline)
            .frame(minHeight: 44)

            // 요일 줄은 넘겨도 움직이지 않게 스크롤 밖에 둔다
            LazyVGrid(columns: columns, spacing: 4) {
                // 영어는 "S M T W T F S"처럼 글자가 겹쳐 글자를 식별자로 쓸 수 없다
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.caption.weight(.semibold)).foregroundStyle(Theme.dim)
                        .accessibilityHidden(true)
                }
            }

            // Apple 캘린더처럼 손가락을 따라 넘기는 시스템 페이징 스크롤. 날짜 누르기·세로 스크롤과 충돌하지 않는다
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(months, id: \.self) { m in
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(Array(cells(for: m).enumerated()), id: \.offset) { _, day in
                                if let day {
                                    cell(day, items: byDay[day] ?? [])
                                } else {
                                    Color.clear.frame(height: 48)
                                }
                            }
                        }
                        .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .onAppear { page = month }
            .onChange(of: page) { _, new in
                if let new, new != month { withAnimation(.snappy) { month = new } }
            }
            .onChange(of: month) { _, new in
                if page != new { withAnimation(.snappy) { page = new } }
                // 아래 목록이 보이는 달을 따라가게, 넘긴 달의 오늘(없으면 1일)을 고른다
                if !calendar.isDate(selected, equalTo: new, toGranularity: .month) {
                    selected = calendar.isDate(.now, equalTo: new, toGranularity: .month) ? calendar.startOfDay(for: .now) : new
                }
            }
        }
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

    /// 넘길 수 있는 달: 오늘 기준 앞뒤 5년(LazyHStack이라 보이는 달만 만든다)
    private var months: [Date] {
        let now = calendar.date(from: calendar.dateComponents([.year, .month], from: .now))!
        return (-60...60).map { calendar.date(byAdding: .month, value: $0, to: now)! }
    }

    /// 그 달의 날짜들. 첫 주의 앞자리와 끝은 nil로 채워 늘 6주(42칸)로 둔다(달마다 높이가 달라 아래 목록이 튀지 않게)
    private func cells(for month: Date) -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month),
              let first = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) else { return [] }
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let days: [Date?] = range.map { calendar.date(byAdding: .day, value: $0 - 1, to: first)! }
        let filled = Array(repeating: nil, count: lead) + days
        return filled + Array(repeating: nil, count: 42 - filled.count)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private func shift(_ months: Int) {
        withAnimation(.snappy) { month = calendar.date(byAdding: .month, value: months, to: month)! }
    }
}
