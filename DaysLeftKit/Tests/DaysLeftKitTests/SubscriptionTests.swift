import Foundation
import Testing
@testable import DaysLeftKit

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
    #expect(Subscription.reminderOffsets(kind: .renewal, cycle: .monthly) == [0])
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

@Test func reminderTimeIsConfigurable() {
    let deadline = seoul.date(from: DateComponents(year: 2026, month: 11, day: 15))!
    let dates = Subscription.reminderDates(deadline: deadline, offsets: [0], hour: 20, minute: 30, calendar: seoul)
    #expect(dates.first?.date == seoul.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 20, minute: 30))!)
}

@Test func renewalsRollOverToNextCycle() {
    let day = { (y: Int, m: Int, d: Int) in seoul.date(from: DateComponents(year: y, month: m, day: d))! }
    let now = day(2026, 3, 10)
    // 마감이 아직 안 지났으면 그대로
    #expect(Subscription.rolledOver(date: day(2026, 3, 20), cycle: .monthly, store: .web, now: now, calendar: seoul) == day(2026, 3, 20))
    // 1/31 월간 → 2/28 → 3/31: 짧은 달을 지나도 원래 날짜(31일)로 돌아온다
    #expect(Subscription.rolledOver(date: day(2026, 1, 31), cycle: .monthly, store: .web, now: now, calendar: seoul) == day(2026, 3, 31))
    // 연간은 해 단위로
    #expect(Subscription.rolledOver(date: day(2025, 3, 1), cycle: .yearly, store: .appStore, now: now, calendar: seoul) == day(2027, 3, 1))
}

@Test func cycleDatesForPrescheduling() {
    let day = { (y: Int, m: Int, d: Int) in seoul.date(from: DateComponents(year: y, month: m, day: d))! }
    // 짧은 달을 지나도 31일로 돌아온다
    #expect(Subscription.cycleDates(from: day(2026, 1, 31), cycle: .monthly, count: 3, calendar: seoul)
        == [day(2026, 1, 31), day(2026, 2, 28), day(2026, 3, 31)])
    #expect(Subscription.cycleDates(from: day(2026, 3, 1), cycle: .yearly, count: 2, calendar: seoul) == [day(2026, 3, 1), day(2027, 3, 1)])
    // 주기가 없으면(체험) 이번 것만
    #expect(Subscription.cycleDates(from: day(2026, 3, 1), cycle: nil, count: 5, calendar: seoul) == [day(2026, 3, 1)])
}

@Test func presetsFollowRegion() {
    #expect(Presets.services(region: "KR").first == "쿠팡")
    #expect(Presets.services(region: "JP").first == "Amazonプライム")
    #expect(Presets.services(region: "US") == Presets.global.map(\.name))
    #expect(Presets.services(region: nil) == Presets.global.map(\.name))
    // 같은 지역 목록 안에 중복 이름이 없어야 목록 화면 id가 겹치지 않는다
    for region in ["KR", "JP", nil] as [String?] {
        let names = Presets.services(region: region)
        #expect(Set(names).count == names.count)
    }
}

@Test(arguments: [
    ("넷플릭스", ServiceCategory.video),
    ("netflix", .video),               // 대소문자 무시
    ("YouTube Music", .music),         // 프리셋에 없지만 "music"이 "tv"보다 먼저 잡힌다
    ("네이버 웹툰 쿠키", .reading),
    ("우리집 OTT TV", .video),
    ("Some VPN", .security),
])
func categoryForName(_ name: String, _ expected: ServiceCategory) {
    #expect(Presets.category(for: name) == expected)
}

@Test func unknownNameHasNoCategory() {
    #expect(Presets.category(for: "Zzyzx") == nil)
}

@Test func presetLogosMatchPresetsAndAssets() throws {
    let names = Set((Presets.korea + Presets.japan + Presets.global).map(\.name))
    // 테스트 파일에서 저장소 루트를 찾아 앱 에셋 폴더를 확인한다(이름을 잘못 쓰면 앱에서 빈 아이콘이 나온다)
    let assets = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../App/Shared/Logos.xcassets")
    for (name, logo) in Presets.logos {
        #expect(names.contains(name), "\(name)는 프리셋에 없다")
        #expect(FileManager.default.fileExists(atPath: assets.appending(path: "\(logo).imageset").path), "\(logo)")
    }
    #expect(Presets.logo(for: "netflix ") == "netflix")  // 대소문자·공백 무시
    #expect(Presets.logo(for: "iCloud+") == nil)        // 대표 앱이 없으면 분야 기호
}

@Test func cancelPagesMatchPresets() {
    let names = Set((Presets.korea + Presets.japan + Presets.global).map(\.name))
    for (name, page) in Presets.cancelPages {
        #expect(names.contains(name), "\(name)는 프리셋에 없다")
        #expect(URL(string: page)?.scheme == "https", "\(page)")
    }
    #expect(Presets.cancelPage(for: "Netflix")?.absoluteString == "https://www.netflix.com/cancelplan")
    #expect(Presets.cancelPage(for: "ChatGPT Plus") != nil)  // 플랜 단어를 떼고 찾는다
    #expect(Presets.cancelPage(for: "쿠팡") == nil)            // 확인된 페이지가 없으면 검색
    for name in Presets.cancelHints.keys {
        #expect(names.contains(name), "\(name)는 프리셋에 없다")
        #expect(Presets.cancelPages[name] == nil, "\(name)는 해지 페이지가 있어 안내가 필요 없다")
    }
    #expect(Presets.cancelHint(for: "쿠팡 와우") != nil)       // 별칭으로도 찾는다
}

@Test func regionalCancelPagesFollowRegion() {
    let names = Set((Presets.korea + Presets.japan + Presets.global).map(\.name))
    for (name, pages) in Presets.regionalCancelPages {
        #expect(names.contains(name), "\(name)는 프리셋에 없다")
        #expect(Presets.cancelPages[name] == nil, "\(name)는 지역 공통 표와 겹친다")
        for page in pages.values { #expect(URL(string: page)?.scheme == "https", "\(page)") }
    }
    #expect(Presets.cancelPage(for: "Amazon Prime", region: "GB")?.host == "www.amazon.co.uk")
    #expect(Presets.cancelPage(for: "Amazonプライム", region: "JP")?.host == "www.amazon.co.jp")
    #expect(Presets.cancelPage(for: "Hulu", region: "US") == nil)  // 일본 Hulu 주소를 미국에 쓰지 않는다
    #expect(Presets.cancelPage(for: "Audible", region: nil) == nil)
    #expect(Presets.cancelPage(for: "Netflix", region: nil) != nil) // 지역 공통 주소는 지역과 무관
}

/// 프리셋은 서비스 이름만 두고, 읽어 온 이름의 플랜 단어는 떼어서 찾는다
@Test(arguments: [
    ("ChatGPT Plus", "ChatGPT"), ("Claude Max", "Claude"), ("Gemini Advanced", "Gemini"), ("YouTube Premium", "YouTube"),
    ("유튜브 프리미엄", "유튜브"), ("ABEMAプレミアム", "ABEMA"), ("Amazon Music Unlimited", "Amazon Music"), ("Apple TV+", "Apple TV"),
    ("Disney+", "Disney+"),            // 이름 자체에 붙은 +는 그대로
    ("Kindle Unlimited", "Kindle Unlimited"), ("PlayStation Plus", "PlayStation Plus"),  // 서비스 이름인 것은 그대로
])
func presetNameDropsPlan(_ name: String, _ expected: String) {
    #expect(Presets.presetName(for: name) == expected)
}

/// 지원 언어(한·영·일) 어느 표기로 입력해도 같은 서비스로 찾는다
@Test(arguments: [
    ("클로드", "Claude"), ("クロード", "Claude"), ("claude", "Claude"), ("클로드 프로", "Claude"),
    ("챗GPT 플러스", "ChatGPT"), ("チャットGPT", "ChatGPT"), ("제미나이", "Gemini"),
    ("Netflix", "Netflix"), ("넷플릭스", "넷플릭스"), ("ネットフリックス", "Netflix"),
    ("ＡＢＥＭＡ", "ABEMA"),            // 전각
    ("유튜브프리미엄", "유튜브"),         // 띄어쓰기 없음
    ("디즈니 플러스", "Disney+"), ("쿠팡 와우", "쿠팡"), ("Coupang", "쿠팡"), ("트위터", "X"),
    ("PS Plus", "PlayStation Plus"), ("킨들 언리미티드", "Kindle Unlimited"),
])
func presetNameAcrossLanguages(_ name: String, _ expected: String) {
    #expect(Presets.presetName(for: name) == expected)
}

@Test func aliasesPointToPresetsWithoutConflict() {
    let names = Set(Presets.allNames)
    for (alias, target) in Presets.aliases {
        #expect(names.contains(target), "\(alias) → \(target)는 프리셋에 없다")
        #expect(Presets.index[Presets.key(alias)] == target, "\(alias)가 다른 프리셋과 겹친다")
    }
    #expect(Presets.logo(for: "클로드") == "claude")
    #expect(Presets.matches("Claude", query: "클로"))      // 서비스 탭 검색
    #expect(!Presets.matches("Claude", query: "넷플"))
}

@Test func presetsHaveNoPlanNames() {
    let keep: Set = ["Disney+", "디즈니+", "Paramount+", "HBO Max", "Kindle Unlimited", "PlayStation Plus"]
    for name in Presets.allNames where !keep.contains(name) {
        #expect(!Presets.planWords.contains { name.lowercased().hasSuffix($0) }, "\(name)")
    }
    #expect(Presets.presetName(for: "YouTube Music Premium") == nil)  // YouTube로 잘못 묶지 않는다
    #expect(Presets.category(for: "YouTube Music Premium") == .music)
}

@Test func iconChoiceRoundTrip() {
    for choice in [ServiceIconChoice.symbol("music.note"), .text("🍿"), .text("A")] {
        #expect(ServiceIconChoice(encoded: choice.encoded) == choice)
    }
    #expect(ServiceIconChoice(encoded: nil) == nil)
    #expect(ServiceIconChoice(encoded: "text:") == nil)
}

#if canImport(AppKit)
import AppKit

/// 기호 이름을 잘못 쓰면 화면에 빈칸이 나오므로 실제로 있는지 확인한다
@Test func allSymbolsExist() {
    for name in ServiceIconChoice.pickerSymbols {
        #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
    }
}
#endif
