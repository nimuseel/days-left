import Foundation
import Testing
@testable import DaysLeftKit

private let ko = Locale(identifier: "ko_KR")
private let us = Locale(identifier: "en_US")
private let jp = Locale(identifier: "ja_JP")
private let de = Locale(identifier: "de_DE")

@Test func defaultCurrencyFollowsRegion() {
    #expect(Price.defaultCurrency(locale: ko) == "KRW")
    #expect(Price.defaultCurrency(locale: jp) == "JPY")
    #expect(Price.currencies(locale: us).first == "USD")
    // 메뉴에는 코드와 짧은 기호("USD $")를 보여 준다(한국 서식의 "US$"가 코드와 겹치지 않게)
    #expect(Price.symbol(for: "USD", locale: ko) == "$")
}

@Test func inputKeepsOnlyDigitsAndGroups() {
    #expect(Price.formatInput("13900", currency: "KRW", locale: ko) == "13,900")
    #expect(Price.formatInput("1만3900원abc", currency: "KRW", locale: ko) == "13,900")
    // 소수가 없는 통화는 소수점 뒤를 버린다(USD에서 JPY로 바꿨을 때 값이 커지지 않게)
    #expect(Price.formatInput("1500.5", currency: "JPY", locale: jp) == "1,500")
    #expect(Price.hasDecimals("USD", locale: ko))
    #expect(!Price.hasDecimals("KRW", locale: us))
    // 소수가 있는 통화는 두 자리까지
    #expect(Price.formatInput("1234.567", currency: "USD", locale: us) == "1,234.56")
    #expect(Price.formatInput("12.", currency: "USD", locale: us) == "12.")
    #expect(Price.formatInput(".5", currency: "USD", locale: us) == "0.5")
    #expect(Price.formatInput("007", currency: "USD", locale: us) == "7")
    #expect(Price.formatInput("abc", currency: "USD", locale: us) == "")
    // 지역마다 구분 기호가 다르다
    #expect(Price.formatInput("1234,5", currency: "EUR", locale: de) == "1.234,5")
}

@Test func savedTextUsesCurrencyFormat() {
    #expect(Price.text(input: "13,900", currency: "KRW", locale: ko) == "₩13,900")
    #expect(Price.text(input: "20", currency: "USD", locale: us) == "$20.00")
    #expect(Price.text(input: "", currency: "USD", locale: us) == nil)
}

@Test(arguments: [
    ("₩13,900", "KRW", "13,900"),
    ("US$20.00", "USD", "20"),
    ("$11.99/month", "USD", "11.99"),
    ("1,500円", "JPY", "1,500"),
    ("17000원", "KRW", "17,000"),
    ("29,000", "KRW", "29,000"),  // 통화 표시가 없으면 기본 통화(ko_KR → KRW)
])
func parsesReadText(text: String, currency: String, input: String) {
    let parsed = Price.parse(text, locale: ko)
    #expect(parsed.currency == currency)
    #expect(parsed.input == input)
}

@Test func monthlyTotalsByCurrency() {
    let date = Date.now
    let subs = [
        Subscription(serviceName: "넷플릭스", kind: .renewal, cycle: .monthly, date: date, priceText: "₩13,500", store: .web),
        Subscription(serviceName: "유튜브", kind: .renewal, cycle: .monthly, date: date, priceText: "₩14,900", store: .appStore, status: .kept),
        Subscription(serviceName: "ChatGPT", kind: .renewal, cycle: .monthly, date: date, priceText: "US$20.00", store: .web),
        Subscription(serviceName: "iCloud", kind: .renewal, cycle: .yearly, date: date, priceText: "₩120,000", store: .appStore),
        // 체험·해지한 구독은 합계에서 빠지고, 금액 없는 갱신은 따로 센다
        Subscription(serviceName: "디즈니", kind: .trial, date: date, priceText: "₩9,900", store: .appStore),
        Subscription(serviceName: "왓챠", kind: .renewal, cycle: .monthly, date: date, priceText: "₩7,900", store: .web, status: .cancelled),
        Subscription(serviceName: "노션", kind: .renewal, cycle: .monthly, date: date, store: .web),
    ]
    let total = Price.monthlyTotals(subs, locale: us)
    // 지역 통화(USD)가 맨 앞
    #expect(total.sums.map(\.currency) == ["USD", "KRW"])
    #expect(total.sums.map(\.amount) == [20, 13_500 + 14_900 + 10_000])
    #expect(total.missing == 1)
    #expect(Price.monthlyTotals(subs, locale: ko).sums.first?.currency == "KRW")
}

@Test func totalsPerPeriod() {
    let date = Date.now
    let netflix = Subscription(serviceName: "넷플릭스", kind: .renewal, cycle: .monthly, date: date, priceText: "₩17,000", store: .web)
    netflix.shareText = "₩4,250"  // 내 몫으로 계산한다
    let subs = [
        netflix,
        // 12로 나눠떨어지지 않는 연간 구독도 1년 금액은 결제 금액 그대로여야 한다
        Subscription(serviceName: "iCloud", kind: .renewal, cycle: .yearly, date: date, priceText: "₩119,000", store: .appStore),
    ]
    #expect(Price.totals(subs, per: .year, locale: ko).sums.map(\.amount) == [4_250 * 12 + 119_000])
    #expect(Price.totals(subs, per: .month, locale: ko).sums.map(\.amount) == Price.monthlyTotals(subs, locale: ko).sums.map(\.amount))
    let day = Price.totals(subs, per: .day, locale: ko).sums[0].amount
    #expect(day.formatted(.currency(code: "KRW").locale(ko)) == "₩466")  // 170,000 ÷ 365 = 465.75…

    let spotify = Subscription(serviceName: "Spotify", kind: .renewal, cycle: .monthly, date: date, priceText: "$11.99", store: .web)
    #expect(Price.totals([spotify], per: .day, locale: us).sums[0].amount.formatted(.currency(code: "USD").locale(us)) == "$0.39")
    #expect(Price.totals([spotify], per: .year, locale: us).sums[0].amount == Decimal(string: "143.88"))
}

@Test func splitShare() {
    // 나눠떨어지지 않으면 통화 소수 자리에서 반올림한다
    #expect(Price.split("17,000", by: 3, currency: "KRW", locale: ko) == "5,667")
    #expect(Price.split("20.00", by: 3, currency: "USD", locale: us) == "6.67")
    #expect(Price.remainder("17,000", minus: "4,250", currency: "KRW", locale: ko) == "₩12,750")
    #expect(Price.remainder("17,000", minus: "17,000", currency: "KRW", locale: ko) == nil)

    // 합계는 결제되는 금액이 아니라 내 몫으로 계산한다
    let s = Subscription(serviceName: "넷플릭스", kind: .renewal, cycle: .monthly, date: .now, priceText: "₩17,000", store: .web)
    s.shareText = "₩4,250"
    #expect(Price.monthlyTotals([s], locale: ko).sums.map(\.amount) == [4_250])
}

@Test func everyCategoryHasSpendingGroup() {
    #expect(ServiceCategory.video.group == .entertainment)
    #expect(ServiceCategory.cloud.group == .work)
    // 6색으로 구분할 수 있도록 묶음은 6개 이하
    #expect(Set(ServiceCategory.allCases.map(\.group)).count == SpendingGroup.allCases.count)
    #expect(SpendingGroup.allCases.count <= 6)
}

@Test func chosenCategoryOverridesGuess() {
    let s = Subscription(serviceName: "동네 헬스장 PT", kind: .renewal, cycle: .monthly, date: .now, store: .web)
    #expect(s.resolvedCategory == nil)  // 이름으로는 모른다
    s.category = .fitness
    #expect(s.resolvedCategory?.group == .health)
}

@Test func chartColorsSwap() {
    #expect(SpendingGroup.colorOrder("") == [0, 1, 2, 3, 4, 5])
    #expect(SpendingGroup.colorOrder("0123") == [0, 1, 2, 3, 4, 5])    // 깨진 값은 기본으로
    // 엔터테인먼트에 블루(1)를 주면 블루를 쓰던 업무·AI가 테라코타(0)를 받는다
    let swapped = SpendingGroup.entertainment.choosing(1, stored: "")
    #expect(swapped == "102345")
    #expect(SpendingGroup.health.choosing(4, stored: swapped) == swapped)  // 이미 그 색이면 그대로
}
