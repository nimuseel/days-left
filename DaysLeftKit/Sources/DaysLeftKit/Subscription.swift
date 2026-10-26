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
    /// 내가 결제하고 여럿이 나눠 낼 때 실제 내 부담("₩4,250"). priceText는 결제일에 빠져나가는 돈, 합계·차트는 이 값을 쓴다
    public var shareText: String? = nil
    public var store: Store
    public var status: Status
    /// 사용자가 고른 아이콘(ServiceIconChoice 인코딩). nil이면 분야 기호 → 첫 글자 순으로 정한다
    public var icon: String? = nil
    /// 사용자가 고른 아이콘 색(팔레트 번호). nil이면 분야 색 → 이름으로 정한 색
    public var colorIndex: Int? = nil
    /// 사용자가 고른 분야. nil이면 이름으로 추측한다(resolvedCategory)
    public var category: ServiceCategory? = nil

    public init(serviceName: String, kind: Kind, cycle: Cycle? = nil, date: Date,
                priceText: String? = nil, store: Store, status: Status = .active, icon: String? = nil, colorIndex: Int? = nil) {
        self.serviceName = serviceName
        self.kind = kind
        self.cycle = cycle
        self.date = date
        self.priceText = priceText
        self.store = store
        self.status = status
        self.icon = icon
        self.colorIndex = colorIndex
    }

    /// 고른 분야, 없으면 이름으로 추측한 분야(모르면 nil). 아이콘 기호·지출 분석 묶음에 쓴다
    public var resolvedCategory: ServiceCategory? { category ?? Presets.category(for: serviceName) }

    /// 지워져 저장소에서 떨어지지 않았는지. 하위 뷰는 부모보다 먼저 다시 그려져 지난 배열을 들고 있을 수 있는데,
    /// 떨어진 객체의 속성을 읽으면 SwiftData가 앱을 종료시킨다(modelContext·isDeleted는 읽어도 안전하다)
    public var isAttached: Bool { modelContext != nil && !isDeleted }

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

    /// 알림을 보낼 날의 마감까지 남은 일수. 체험은 3일 전·당일, 연간 갱신은 14일 전·3일 전·당일, 월간 갱신은 당일.
    /// 월간을 기본 끔으로 뒀더니 알림이 하나도 없다는 사실을 사용자가 알 수 없어서(사용성 검토) 당일 알림을 준다.
    public static func reminderOffsets(kind: Kind, cycle: Cycle?) -> [Int] {
        switch (kind, cycle) {
        case (.trial, _): [3, 0]
        case (.renewal, .yearly): [14, 3, 0]
        case (.renewal, _): [0]
        }
    }

    /// 마감 n일 전, 지정한 시각(기본 오전 9시)
    public static func reminderDates(deadline: Date, offsets: [Int], hour: Int = 9, minute: Int = 0,
                                     calendar: Calendar = .current) -> [(daysLeft: Int, date: Date)] {
        offsets.map { days in
            let day = calendar.date(byAdding: .day, value: -days, to: deadline)!
            return (days, calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!)
        }
    }

    /// 이번 갱신일부터 count주기의 갱신일. 앱을 열지 않아도 다음 주기 알림이 오도록 미리 예약할 때 쓴다.
    /// rolledOver처럼 매번 원래 갱신일에서 n주기 뒤를 계산해 짧은 달을 지나도 날짜가 줄지 않는다. 주기가 없으면 이번 것만.
    public static func cycleDates(from date: Date, cycle: Cycle?, count: Int, calendar: Calendar = .current) -> [Date] {
        guard let cycle else { return [date] }
        return (0..<count).map { calendar.date(byAdding: cycle == .monthly ? .month : .year, value: $0, to: date)! }
    }

    /// 해지 마감이 지난 갱신을 다음 주기로 넘긴 갱신일. 마감이 오늘 이후가 될 때까지 넘긴다.
    /// 31일처럼 짧은 달을 지나면 날짜가 줄어드는 문제를 피하려고, 매번 원래 갱신일에서 n주기 뒤를 계산한다.
    public static func rolledOver(date: Date, cycle: Cycle, store: Store, now: Date = .now,
                                  calendar: Calendar = .current) -> Date {
        var n = 0
        var next = date
        while daysLeft(until: deadline(for: next, store: store, calendar: calendar), now: now, calendar: calendar) < 0 {
            n += 1
            next = calendar.date(byAdding: cycle == .monthly ? .month : .year, value: n, to: date)!
        }
        return next
    }
}
