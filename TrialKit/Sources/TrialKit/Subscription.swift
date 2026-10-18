import Foundation
import SwiftData

@Model
public final class Subscription {
    public enum Kind: String, Codable, CaseIterable, Sendable { case trial, renewal }
    public enum Cycle: String, Codable, CaseIterable, Sendable { case monthly, yearly }
    public enum Store: String, Codable, CaseIterable, Sendable { case appStore, web }
    public enum Status: String, Codable, CaseIterable, Sendable { case active, cancelled, kept }

    /// 알림 식별자에 쓰는 고정 ID
    public var uuid = UUID()
    public var serviceName: String
    public var kind: Kind
    public var cycle: Cycle?
    /// 체험이면 유료 전환일, 갱신이면 갱신일
    public var date: Date
    /// OCR로 읽은 원문 그대로 (예: "월 ₩14,900")
    public var priceText: String?
    public var store: Store
    public var status: Status

    public init(serviceName: String, kind: Kind, cycle: Cycle? = nil, date: Date,
                priceText: String? = nil, store: Store, status: Status = .active) {
        self.serviceName = serviceName
        self.kind = kind
        self.cycle = cycle
        self.date = date
        self.priceText = priceText
        self.store = store
        self.status = status
    }

    /// 안전하게 해지할 수 있는 마지막 날(그날 0시).
    public var deadline: Date { Self.deadline(for: date, store: store) }

    /// App Store: Apple은 종료 24시간 전까지 해지하라고 안내하는데, 화면에는 가입 시각 없이 날짜만 나온다.
    /// 가입 시각이 0시였다면 종료 전날 0시가 실제 마감이므로, 그 전날 하루가 끝까지 안전한 마지막 날이다.
    /// 웹·카드: 정해진 규칙이 없고 대개 갱신일에 결제되지만 결제 시각을 모르므로 전날까지로 잡는다.
    public static func deadline(for date: Date, store: Store, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: store == .appStore ? -2 : -1, to: calendar.startOfDay(for: date))!
    }

    /// 오늘부터 마감일까지 남은 일수. 0이면 오늘이 마지막 날, 음수면 지났다.
    public static func daysLeft(until deadline: Date, now: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: deadline).day ?? 0
    }

    /// 알림을 보낼 날의 마감까지 남은 일수. 체험은 3일 전·당일, 연간 갱신은 14일 전·3일 전·당일.
    /// ponytail: 월간 갱신은 계획대로 기본 끔. 설정 화면이 생기면 켤 수 있게 한다.
    public static func reminderOffsets(kind: Kind, cycle: Cycle?) -> [Int] {
        switch (kind, cycle) {
        case (.trial, _): [3, 0]
        case (.renewal, .yearly): [14, 3, 0]
        case (.renewal, _): []
        }
    }

    /// 마감 n일 전 오전 9시
    public static func reminderDates(deadline: Date, offsets: [Int], calendar: Calendar = .current) -> [(daysLeft: Int, date: Date)] {
        offsets.map { days in
            let day = calendar.date(byAdding: .day, value: -days, to: deadline)!
            return (days, calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)!)
        }
    }
}
