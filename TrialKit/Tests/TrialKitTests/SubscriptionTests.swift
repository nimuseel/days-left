import Foundation
import Testing
@testable import TrialKit

private var seoul: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    return calendar
}

@Test func deadlineDependsOnStore() {
    let end = seoul.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 15))!
    // App Store: 가입이 0시였다면 11/16 0시가 실제 마감 → 11/15가 안전한 마지막 날
    #expect(Subscription.deadline(for: end, store: .appStore, calendar: seoul)
        == seoul.date(from: DateComponents(year: 2026, month: 11, day: 15))!)
    // 웹·카드: 갱신일 전날
    #expect(Subscription.deadline(for: end, store: .web, calendar: seoul)
        == seoul.date(from: DateComponents(year: 2026, month: 11, day: 16))!)
}

@Test func daysLeftCountsWholeDays() {
    let deadline = seoul.date(from: DateComponents(year: 2026, month: 11, day: 15))!
    let at = { (d: Int, h: Int) in seoul.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h))! }
    #expect(Subscription.daysLeft(until: deadline, now: at(12, 23), calendar: seoul) == 3)
    #expect(Subscription.daysLeft(until: deadline, now: at(15, 22), calendar: seoul) == 0)
    #expect(Subscription.daysLeft(until: deadline, now: at(16, 1), calendar: seoul) == -1)
}

@Test func reminderOffsetsByKind() {
    #expect(Subscription.reminderOffsets(kind: .trial, cycle: nil) == [3, 0])
    #expect(Subscription.reminderOffsets(kind: .renewal, cycle: .yearly) == [14, 3, 0])
    #expect(Subscription.reminderOffsets(kind: .renewal, cycle: .monthly) == [])
}

@Test func remindersFireAtNineOnOffsetDays() {
    let deadline = seoul.date(from: DateComponents(year: 2026, month: 11, day: 15))!
    let dates = Subscription.reminderDates(deadline: deadline, offsets: [3, 0], calendar: seoul)
    #expect(dates.map(\.daysLeft) == [3, 0])
    #expect(dates.map(\.date) == [
        seoul.date(from: DateComponents(year: 2026, month: 11, day: 12, hour: 9))!,
        seoul.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 9))!,
    ])
}

@Test func presetsFollowRegion() {
    #expect(Presets.services(region: "KR").first == "쿠팡 와우")
    #expect(Presets.services(region: "JP").first == "Amazonプライム")
    #expect(Presets.services(region: "US") == Presets.fallback)
    #expect(Presets.services(region: nil) == Presets.fallback)
}
