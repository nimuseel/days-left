import SwiftUI
import DaysLeftKit

/// 타임라인의 하루 묶음. id는 마감까지 남은 일수(지남 -1, 오늘 0, 내일 1, …, 일주일 뒤 이후는 7)
struct DayGroup: Identifiable {
    let id: Int
    let items: [Subscription]

    /// 진행 중인 구독을 마감일 기준으로 묶는다. 결제 경로마다 마감이 달라 갱신일이 아니라 마감일로 묶는다.
    static func make(_ subscriptions: [Subscription]) -> [DayGroup] {
        let sorted = subscriptions.sorted { $0.deadline < $1.deadline }
        let bucket = { (s: Subscription) in min(max(Subscription.daysLeft(until: s.deadline), -1), 7) }
        return Dictionary(grouping: sorted, by: bucket)
            .map { DayGroup(id: $0.key, items: $0.value) }
            .sorted { $0.id < $1.id }
    }

    var title: Text {
        switch id {
        case ..<0: Text("마감 지남")
        case 0: Text("오늘")
        case 1: Text("내일")
        case 7...: Text("나중에")
        default: Text(Calendar.current.date(byAdding: .day, value: id, to: .now)!
            .formatted(.dateTime.month().day().weekday(.wide)))
        }
    }
}

/// 오늘부터 7일. 마감이 있는 날에 점을 찍고, 누르면 그날로 스크롤한다.
struct WeekStrip: View {
    let subscriptions: [Subscription]
    let select: (Int) -> Void

    var body: some View {
        let calendar = Calendar.current
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: .now)!
                let count = subscriptions.filter { $0.isAttached && Subscription.daysLeft(until: $0.deadline) == offset }.count
                let cell = VStack(spacing: 6) {
                    Text(date.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(offset == 0 ? Theme.onTodayPill : Theme.dim)
                    // 한국어·일본어는 day 형식에 "일/日"이 붙어 칸이 넘치므로 숫자만 쓴다
                    Text(verbatim: String(calendar.component(.day, from: date)))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(offset == 0 ? Theme.onTodayPill : count > 0 ? Color.primary : Theme.dim)
                    HStack(spacing: 3) {
                        ForEach(0..<min(count, 3), id: \.self) { _ in
                            Circle().frame(width: 6, height: 6)
                        }
                    }
                    .frame(height: 6)
                    .foregroundStyle(offset == 0 ? Theme.onTodayPill : Theme.urgencyFill(offset))
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.vertical, 10)
                .background {
                    if offset == 0 { RoundedRectangle(cornerRadius: Metrics.pillRadius).fill(Theme.todayPill) }
                }

                // 마감 없는 날은 누를 것이 없으므로 버튼이 아닌 글자로 둔다(비활성 버튼은 너무 흐려 읽기 어렵다)
                Group {
                    if count > 0 {
                        Button { select(offset) } label: { cell }.buttonStyle(.plain)
                    } else {
                        cell
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(date.formatted(.dateTime.month().day().weekday(.wide))))
                .accessibilityValue(Text("마감 \(count)개"))
            }
        }

    }
}

/// 타임라인의 구독 한 줄. 3일 이내 마감이면 해지하러 갈 수 있는 버튼을, 끝난 체험이면 결과를 묻는 버튼을 붙인다.
/// 버튼 안에 버튼을 넣으면 List에서 안쪽 버튼이 눌리지 않으므로, 편집 버튼과 다른 버튼을 나란히 둔다.
struct TimelineRow: View {
    let subscription: Subscription
    let edit: () -> Void
    let cancel: () -> Void
    /// 끝난 체험의 결과: true면 해지함, false면 유료로 계속 씀
    let resolveTrial: (_ cancelled: Bool) -> Void
    /// 날짜별 묶음이 없는 목록 보기에서는 남은 날을 항상 보여 준다
    var alwaysShowsCountdown = false
    /// 목록 보기처럼 훑어보는 화면에서는 해지 링크·체험 결과 버튼을 빼고 한 줄로 보여 준다(편집 화면에서 할 수 있다)
    var showsActions = true

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if subscription.isAttached { content }
    }

    @ViewBuilder private var content: some View {
        let s = subscription
        let days = Subscription.daysLeft(until: s.deadline)
        let cancelled = s.status == .cancelled
        // 체험이 끝났으면(유료 전환일이 지났으면) 해지 링크 대신 결과를 묻는다
        let trialEnded = s.kind == .trial && !cancelled
            && Calendar.current.startOfDay(for: s.date) < Calendar.current.startOfDay(for: .now)
        VStack(alignment: .leading, spacing: Metrics.stack) {
            Button(action: edit) { summary(s, days: days, cancelled: cancelled) }
                .buttonStyle(.plain)

            if !showsActions {
                EmptyView()
            } else if trialEnded {
                VStack(alignment: .leading, spacing: 8) {
                    Text("체험이 끝났어요. 어떻게 됐나요?").font(.subheadline.weight(.semibold))
                    HStack {
                        Button("해지했어요") { resolveTrial(true) }
                            .buttonStyle(.bordered)
                        Button("유료로 쓰는 중") { resolveTrial(false) }
                            .buttonStyle(.bordered)
                    }
                    .controlSize(.small)
                }
            } else if !cancelled && days <= 3 {
                // 오늘이 마지막 날이면 강조, 1~3일 남았으면 보조 버튼
                Button(action: cancel) {
                    Label("해지하러 가기", systemImage: "arrow.up.forward.app")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(days <= 0 ? Theme.urgentAction : Theme.urgentAction.opacity(0.25))
                .foregroundStyle(days <= 0 ? Color.white : Theme.urgent)
            }
        }
        .padding(Metrics.cardPadding)
        .cardStyle()
    }

    private func summary(_ s: Subscription, days: Int, cancelled: Bool) -> some View {
        // 접근성 글자 크기에서는 가로로 놓으면 이름·금액이 좁아지므로 세로로 쌓는다
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: Metrics.stack))
                           : AnyLayout(HStackLayout(spacing: Metrics.stack))
        return HStack(spacing: Metrics.stack) {
            RoundedRectangle(cornerRadius: 2)
                .fill(cancelled ? Color.secondary.opacity(0.4) : Theme.urgencyFill(days))
                .frame(width: 4)
                .accessibilityHidden(true)
            layout {
                ServiceIcon(name: s.serviceName, icon: s.icon, colorIndex: s.colorIndex, category: s.category)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: s.serviceName).font(.headline).lineLimit(large ? nil : 2)
                    (kindText(s) + Text(verbatim: " · ") + Text(s.store == .appStore ? "App Store" : "웹·카드"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if s.status == .kept {
                        // 알림에서 "유지할게요"를 눌러 알림을 끈 구독
                        Label("알림 끔", systemImage: "bell.slash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.dim)
                    }
                }
                if !large { Spacer(minLength: 8) }
                VStack(alignment: large ? .leading : .trailing, spacing: 2) {
                    if let price = s.priceText {
                        Text(verbatim: price).font(.subheadline.weight(.semibold)).monospacedDigit()
                        if let share = s.shareText {
                            Text("내 몫 \(share)").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    // 날짜 묶음 제목이 이미 날짜를 말해 주므로, 날짜가 묶음에 드러나지 않는 경우에만 D-n을 보여 준다
                    if !cancelled && (alwaysShowsCountdown || days > 6 || days < 0) {
                        Countdown(days: days, style: .subheadline).foregroundStyle(Theme.urgency(days))
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func kindText(_ s: Subscription) -> Text {
        switch (s.kind, s.cycle) {
        case (.trial, _): Text("무료 체험")
        case (.renewal, .yearly): Text("연간")
        case (.renewal, .monthly): Text("월간")
        case (.renewal, nil): Text("정기 갱신")
        }
    }
}

/// 오늘 마감이 없을 때 보여 주는 안심 카드
struct ClearTodayCard: View {
    let next: Subscription?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("오늘은 해지할 구독이 없어요").font(.headline)
                if let next {
                    Text("다음 마감: \(next.serviceName), \(next.deadline.formatted(.dateTime.month().day()))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Metrics.cardPadding)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}
