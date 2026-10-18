import Foundation
import SwiftData
import TrialKit
import UserNotifications

enum Reminders {
    static let category = "DEADLINE"
    static let cancelAction = "CANCEL"
    static let keepAction = "KEEP"
    /// iOS가 앱마다 대기시켜 주는 로컬 알림 최대 개수
    static let pendingLimit = 64

    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// 저장된 구독 전체로 알림을 다시 건다. 앱과 공유 확장이 같은 저장소를 보므로 어디서 불러도 결과가 같다.
    @MainActor
    static func reschedule(_ context: ModelContext) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        let upcoming = subscriptions
            .filter { $0.status == .active }
            .flatMap { s in
                Subscription.reminderDates(deadline: s.deadline, offsets: Subscription.reminderOffsets(kind: s.kind, cycle: s.cycle))
                    .map { (subscription: s, daysLeft: $0.daysLeft, date: $0.date) }
            }
            .filter { $0.date > .now }
            .sorted { $0.date < $1.date }
            .prefix(pendingLimit)

        for item in upcoming {
            let s = item.subscription
            let content = UNMutableNotificationContent()
            content.title = s.serviceName
            content.body = body(daysLeft: item.daysLeft, kind: s.kind, price: s.priceText)
            content.sound = .default
            content.categoryIdentifier = category
            content.userInfo = ["uuid": s.uuid.uuidString]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            let request = UNNotificationRequest(identifier: "\(s.uuid.uuidString)-\(item.daysLeft)", content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
            try? await center.add(request)
        }
    }

    static func body(daysLeft: Int, kind: Subscription.Kind, price: String?) -> String {
        // 언어마다 어순이 달라 문장 단위로 번역한다. 금액은 원문 표기 그대로 괄호로 붙인다.
        let sentence = switch (kind, daysLeft == 0) {
        case (.trial, true): String(localized: "오늘까지 해지하지 않으면 유료로 바뀌어요.")
        case (.trial, false): String(localized: "\(daysLeft)일 안에 해지하지 않으면 유료로 바뀌어요.")
        case (.renewal, true): String(localized: "오늘까지 해지하지 않으면 자동 갱신돼요.")
        case (.renewal, false): String(localized: "\(daysLeft)일 안에 해지하지 않으면 자동 갱신돼요.")
        }
        let charge = price.map { " (\($0))" } ?? ""
        let note = kind == .trial ? " " + String(localized: "서비스에 따라 미리 해지하면 체험이 바로 끝날 수 있어요.") : ""
        return sentence + charge + note
    }

    /// App Store 결제는 구독 관리 화면, 웹 결제는 해지 방법 검색으로 보낸다.
    /// ponytail: 웹 결제는 검색으로 대신한다. 서비스별 해지 페이지 URL은 확인된 것부터 프리셋에 추가한다.
    static func cancelURL(for s: Subscription) -> URL {
        if s.store == .appStore { return URL(string: "https://apps.apple.com/account/subscriptions")! }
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
