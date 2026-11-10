import Foundation
import SwiftData
import DaysLeftKit
import UserNotifications

enum Reminders {
    static let category = "DEADLINE"
    static let cancelAction = "CANCEL"
    static let keepAction = "KEEP"
    /// iOS가 앱마다 대기시켜 주는 로컬 알림 최대 개수
    static let pendingLimit = 64

    /// 앱·공유 확장·단축어가 함께 보는 설정(App Group)
    // Swift 6에서 UserDefaults를 전역 상수로 두면 동시성 검사에 걸려 매번 가져온다(같은 저장소를 가리킨다)
    static var defaults: UserDefaults { UserDefaults(suiteName: SharedStore.appGroup)! }
    static let hourKey = "reminderHour"
    static let minuteKey = "reminderMinute"
    static let enabledKey = "remindersEnabled"
    private static let pendingCancelKey = "pendingCancelCheck"

    /// 앱 안에서 알림을 껐는지. iOS 권한과 별개로, 끄면 예약된 알림을 모두 지운다
    static var enabled: Bool { defaults.object(forKey: enabledKey) as? Bool ?? true }

    /// 알림 시각. 설정 화면에서 바꾸며 기본은 오전 9시
    static var reminderTime: (hour: Int, minute: Int) {
        (defaults.object(forKey: hourKey) as? Int ?? 9, defaults.object(forKey: minuteKey) as? Int ?? 0)
    }

    /// 종류별 알림 시점(마감 n일 전, 큰 수부터). 알림 설정에서 바꾸며 기본은 Subscription.reminderOffsets
    static func offsets(kind: Subscription.Kind, cycle: Subscription.Cycle?) -> [Int] {
        defaults.array(forKey: offsetsKey(kind: kind, cycle: cycle)) as? [Int] ?? Subscription.reminderOffsets(kind: kind, cycle: cycle)
    }

    static func offsetsKey(kind: Subscription.Kind, cycle: Subscription.Cycle?) -> String {
        switch (kind, cycle) {
        case (.trial, _): "offsetsTrial"
        case (.renewal, .yearly): "offsetsYearly"
        case (.renewal, _): "offsetsMonthly"
        }
    }

    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// 해지 페이지를 열 때 기억해 두고, 앱으로 돌아오면 "해지하셨나요?"를 묻는다
    static func cancelLink(for s: Subscription) -> URL {
        defaults.set(s.uuid.uuidString, forKey: pendingCancelKey)
        return cancelURL(for: s)
    }

    static func takePendingCancelCheck() -> UUID? {
        defer { defaults.removeObject(forKey: pendingCancelKey) }
        return defaults.string(forKey: pendingCancelKey).flatMap(UUID.init)
    }

    /// 해지 마감이 지난 갱신을 다음 주기로 넘긴다. 그대로 두면 "마감 지남"이 쌓이고 다음 알림도 걸리지 않는다.
    @MainActor
    static func rollOverRenewals(_ context: ModelContext) {
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        var changed = false
        for s in subscriptions where s.kind == .renewal && s.status != .cancelled {
            guard let cycle = s.cycle else { continue }
            let next = Subscription.rolledOver(date: s.date, cycle: cycle, store: s.store)
            if next != s.date {
                s.date = next
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    /// 저장된 구독 전체로 알림을 다시 건다. 앱과 공유 확장이 같은 저장소를 보므로 어디서 불러도 결과가 같다.
    @MainActor
    static func reschedule(_ context: ModelContext) async {
        // 설정을 연달아 바꾸면 여러 번 겹쳐 불린다. 지우고 다시 거는 중간에 섞이면 옛 알림이 남으므로 차례로 돌린다
        let previous = running
        let task = Task { await previous?.value; await scheduleAll(context) }
        running = task
        await task.value
        // 저장할 때마다 불리는 곳이라 위젯 새로고침도 여기서 한다
        WidgetLink.reload()
    }

    @MainActor private static var running: Task<Void, Never>?

    @MainActor
    private static func scheduleAll(_ context: ModelContext) async {
        rollOverRenewals(context)
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }

        let time = reminderTime
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        // 갱신은 다음 주기들까지 미리 건다(앱을 열지 않아도 이어서 오게). 한도를 넘는 만큼은 아래에서 잘린다
        let candidates = subscriptions
            .filter { $0.status == .active }
            .flatMap { s in
                Subscription.cycleDates(from: s.date, cycle: s.kind == .renewal ? s.cycle : nil, count: pendingLimit).flatMap { date in
                    Subscription.reminderDates(deadline: Subscription.deadline(for: date, store: s.store),
                                               offsets: offsets(kind: s.kind, cycle: s.cycle),
                                               hour: time.hour, minute: time.minute)
                        .map { (subscription: s, daysLeft: $0.daysLeft, date: $0.date) }
                }
            }
            .filter { $0.date > .now }
            .sorted { $0.date < $1.date }
        // 마지막 한 자리는 "앱을 열어 주세요" 알림에 남긴다
        let upcoming = candidates.prefix(pendingLimit - 1)

        // 구독 객체는 기다리기(await) 전에 모두 읽어 요청으로 만들어 둔다. 기다리는 사이 앱 복귀 시 rollback이나
        // 삭제로 객체가 저장소에서 떨어지면, 그 뒤에 kind 등을 읽는 순간 SwiftData가 앱을 종료시킨다
        var requests = upcoming.map { item in
            let s = item.subscription
            let content = UNMutableNotificationContent()
            // 제목이 서비스명이면 그 서비스가 보낸 알림으로 오해하기 쉬워, 제목은 앱 이름으로 두고 서비스명은 본문에 넣는다
            content.title = String(localized: "며칠남았지?")
            content.body = body(serviceName: s.serviceName, daysLeft: item.daysLeft, kind: s.kind,
                                price: SubscriptionCard.priceLabel(s.priceText, share: s.shareText))
            content.sound = .default
            content.categoryIdentifier = category
            content.userInfo = ["uuid": s.uuid.uuidString]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            // 주기마다 남은 일수가 같으므로 날짜로 구별한다
            return UNNotificationRequest(identifier: "\(s.uuid.uuidString)-\(Int(item.date.timeIntervalSince1970))", content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
        }

        // 걸지 못한 알림이 남았으면, 그 첫 알림 하루 전에 앱을 열어 다시 채우도록 알린다
        if candidates.count > upcoming.count,
           let date = Calendar.current.date(byAdding: .day, value: -1, to: candidates[upcoming.count].date), date > .now {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "알림을 이어서 받으려면 앱을 열어 주세요")
            content.body = String(localized: "다음 마감 알림을 미리 예약해 둘게요. 한 번 열기만 하면 돼요.")
            content.sound = .default
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            requests.append(UNNotificationRequest(identifier: "refill", content: content,
                                                  trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))
        }

        for request in requests {
            try? await center.add(request)
        }
    }

    static func body(serviceName: String, daysLeft: Int, kind: Subscription.Kind, price: String?) -> String {
        // 언어마다 어순이 달라 문장 단위로 번역한다. 금액은 원문 표기 그대로 괄호로 붙인다.
        let sentence = switch (kind, daysLeft == 0) {
        case (.trial, true): String(localized: "오늘까지 해지하지 않으면 유료로 바뀌어요.")
        case (.trial, false): String(localized: "\(daysLeft)일 안에 해지하지 않으면 유료로 바뀌어요.")
        case (.renewal, true): String(localized: "오늘까지 해지하지 않으면 자동 갱신돼요.")
        case (.renewal, false): String(localized: "\(daysLeft)일 안에 해지하지 않으면 자동 갱신돼요.")
        }
        let charge = price.map { " (\($0))" } ?? ""
        let note = kind == .trial ? " " + String(localized: "서비스에 따라 미리 해지하면 체험이 바로 끝날 수 있어요.") : ""
        return "\(serviceName): " + sentence + charge + note
    }

    /// App Store 결제는 구독 관리 화면, 웹 결제는 확인된 해지 페이지(Presets.cancelPages), 없으면 해지 방법 검색으로 보낸다.
    static func cancelURL(for s: Subscription) -> URL {
        if s.store == .appStore { return URL(string: "https://apps.apple.com/account/subscriptions")! }
        if let page = Presets.cancelPage(for: s.serviceName) { return page }
        let word = switch Locale.current.language.languageCode?.identifier {
        case "ko": "해지"
        case "ja": "解約"
        default: "cancel subscription"
        }
        var url = URLComponents(string: "https://www.google.com/search")!
        url.queryItems = [URLQueryItem(name: "q", value: "\(s.serviceName) \(word)")]
        return url.url!
    }
}
