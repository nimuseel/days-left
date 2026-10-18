import Foundation
import Testing
@testable import TrialKit

@Test func deadlineIsStartOfPreviousDay() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    let end = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 15))!
    let expected = calendar.date(from: DateComponents(year: 2026, month: 11, day: 16))!
    #expect(Subscription.deadline(for: end, calendar: calendar) == expected)
}

@Test func presetsFollowRegion() {
    #expect(Presets.services(region: "KR").first == "쿠팡 와우")
    #expect(Presets.services(region: "JP").first == "Amazonプライム")
    #expect(Presets.services(region: "US") == Presets.fallback)
    #expect(Presets.services(region: nil) == Presets.fallback)
}
