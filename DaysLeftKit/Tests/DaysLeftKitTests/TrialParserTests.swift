import Foundation
import Testing
@testable import DaysLeftKit

private let fixtures = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("fixtures")

private struct Expected: Decodable, Equatable {
    let service: String
    let kind: String
    let date: String
    let price: String?
}

private func expectedFixtures() throws -> [(String, [Expected])] {
    let data = try Data(contentsOf: fixtures.appendingPathComponent("expected.json"))
    let raw = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    return try raw.keys.filter { !$0.hasPrefix("_") }.sorted().map { name in
        let items = try JSONSerialization.data(withJSONObject: raw[name]!)
        return (name, try JSONDecoder().decode([Expected].self, from: items))
    }
}

@Test(arguments: try expectedFixtures().map(\.0))
func appleScreenFixture(_ name: String) throws {
    let expected = try expectedFixtures().first { $0.0 == name }!.1
    let lines = try JSONDecoder().decode(
        [OCRLine].self, from: Data(contentsOf: fixtures.appendingPathComponent("ocr/\(name).json")))

    // OCR이 대소문자를 틀리는 경우가 있어("iTunes" → "ITunes") 서비스명은 대소문자를 무시하고 비교한다
    let actual = TrialParser.parseAppleSubscriptions(lines).map {
        Expected(service: $0.service.lowercased(), kind: $0.kind.rawValue,
                 date: String(format: "%04d-%02d-%02d", $0.date.year!, $0.date.month!, $0.date.day!),
                 price: $0.price)
    }
    #expect(actual == expected.map { Expected(service: $0.service.lowercased(), kind: $0.kind, date: $0.date, price: $0.price) })
}

@Test(arguments: [
    ("2026. 11. 17.", "2026-11-17"),
    ("2026년 11월 17일에 종료", "2026-11-17"),
    ("2026年11月17日に終了", "2026-11-17"),
    ("Renews Nov 17, 2026", "2026-11-17"),
    ("Renews November 17, 2026", "2026-11-17"),
    ("Expires 17 Nov 2026", "2026-11-17"),
    ("Your trial ends on 2026-11-17", "2026-11-17"),
    // 연도 없는 날짜는 기준일(2026-10-18)에 가장 가까운 해
    ("Renews Nov 17", "2026-11-17"),
    ("11월 17일 갱신", "2026-11-17"),
    ("1月5日に更新", "2027-01-05"),
    ("Expired Sep 25", "2026-09-25"),
])
func dateFormats(_ text: String, _ expected: String) {
    let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 10, day: 18))!
    let d = TrialParser.date(in: text, now: now)
    #expect(d.map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) } == expected)
}

@Test(arguments: ["15:22", "8:434", "Apple Music 개인 구독 멤버십 (6개월)", "100가지 이상의 게임", "1か月無料"])
func notDates(_ text: String) {
    #expect(TrialParser.date(in: text, now: .now) == nil)
}

@Test func sharedTextKeepsLineOrder() {
    // 공유 시트로 받은 Apple 구독 화면 텍스트도 이미지와 같은 규칙으로 읽힌다
    let text = "Apple Arcade\nApple Arcade（月間）\n1か月無料\n更新：2019年10月19日\n¥600"
    let detected = TrialParser.parseAppleSubscriptions(OCRLine.lines(fromText: text))
    #expect(detected == [DetectedSubscription(service: "Apple Arcade", kind: .trial,
                                              date: DateComponents(year: 2019, month: 10, day: 19), price: "¥600",
                                              nameCandidates: ["Apple Arcade", "Apple Arcade（月間）"])])

    let mail = "Your free trial of Canva Pro ends on Nov 17, 2026.\n\nYou'll be charged $14.99/month."
    let c = TrialParser.candidates(OCRLine.lines(fromText: mail))
    #expect(c.dates == [DateComponents(year: 2026, month: 11, day: 17)])
    #expect(c.prices == ["$14.99"])
}

@Test func unknownServiceOnDetailIsLeftForUser() {
    // iOS 26 상세: 금액·날짜 앞 아이콘 때문에 열이 어긋난다. 모르는 서비스는 추측하지 않고 후보만 준다
    let lines = [
        OCRLine(text: "14:18", x: 0.08, y: 0.955), OCRLine(text: "Bubble", x: 0.09, y: 0.70),
        OCRLine(text: "Bubble for STARSHIP", x: 0.09, y: 0.66), OCRLine(text: "₩5,000 per month", x: 0.17, y: 0.59),
        OCRLine(text: "Renews 9 November", x: 0.17, y: 0.567),
    ]
    let detected = TrialParser.parseAppleSubscriptions(lines, now: Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 10, day: 20))!)
    #expect(detected.map(\.service) == [""])
    #expect(detected.first?.nameCandidates == ["Bubble for STARSHIP", "Bubble"])
    #expect(detected.first?.price == "₩5,000")
}

@Test(arguments: [
    ("Payment method\nVisa •••• 4242", true),
    ("결제 수단: 신한카드 (1234)", true),
    ("Card ending **** 1234", true),
    ("お支払い方法：クレジットカード", true),
    ("Paid with PayPal", true),
    // Apple 영수증에도 카드가 나오지만 App Store 결제다
    ("App Store\nApple Music\nVisa •••• 4242", false),
    ("Your free trial ends on Nov 17, 2026.", false),
])
func cardPayment(_ text: String, _ expected: Bool) {
    #expect(TrialParser.isCardPayment(OCRLine.lines(fromText: text)) == expected)
}

@Test(arguments: try expectedFixtures().map(\.0))
func appleScreensAreNotCardPayment(_ name: String) throws {
    let lines = try JSONDecoder().decode(
        [OCRLine].self, from: Data(contentsOf: fixtures.appendingPathComponent("ocr/\(name).json")))
    #expect(!TrialParser.isCardPayment(lines))
}

private let today = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 10, day: 18))!
private let coupang = OCRLine.lines(fromText: "쿠팡 와우 멤버십\n무료체험 종료일: 2026.11.17\n이후 매월 7,890원이 결제됩니다\n결제수단 신한카드")

@Test func acceptKeepsValuesFoundInText() {
    let d = TrialParser.accept(service: "쿠팡 와우", isTrial: true, date: "2026-11-17", price: "월 7,890원",
                               cycle: .monthly, lines: coupang, now: today)
    #expect(d == DetectedSubscription(service: "쿠팡 와우", kind: .trial, date: DateComponents(year: 2026, month: 11, day: 17),
                                      price: "7,890원", cycle: .monthly))
}

@Test func acceptRejectsHallucinations() {
    // 원문에 없는 날짜면 버린다
    #expect(TrialParser.accept(service: "쿠팡 와우", isTrial: true, date: "2026-12-01", price: "",
                               cycle: nil, lines: coupang, now: today) == nil)
    // 원문에 없는 서비스명·금액은 비운다
    let d = TrialParser.accept(service: "Netflix", isTrial: true, date: "2026-11-17", price: "$9.99",
                               cycle: nil, lines: coupang, now: today)
    #expect(d?.service == "")
    #expect(d?.price == nil)
}

/// 실제 기기 안 모델로 돌리는 평가. Apple Intelligence가 켜진 Mac에서만 실행된다.
private var liveModelAvailable: Bool {
    if #available(macOS 26.0, iOS 26.0, *) { SubscriptionExtractor.isAvailable } else { false }
}

@Test(.enabled(if: liveModelAvailable), arguments: [
    ("쿠팡 와우 멤버십\n무료체험 종료일: 2026.11.17\n이후 매월 7,890원이 결제됩니다\n결제수단 신한카드", "쿠팡", "2026-11-17", "7,890원"),
    ("Your free trial of Canva Pro ends on Nov 17, 2026.\nAfter that you'll be charged $14.99/month.\nVisa •••• 4242", "Canva", "2026-11-17", "$14.99"),
    ("Amazonプライム 無料体験\n2026年11月17日に終了します\n終了後は月額600円が請求されます", "Amazon", "2026-11-17", "600円"),
])
func liveExtraction(_ text: String, _ service: String, _ date: String, _ price: String) async throws {
    guard #available(macOS 26.0, iOS 26.0, *) else { return }
    let d = try #require(try await SubscriptionExtractor.extract(from: OCRLine.lines(fromText: text), now: today))
    #expect(d.service.localizedCaseInsensitiveContains(service))
    #expect(d.kind == .trial)
    #expect(String(format: "%04d-%02d-%02d", d.date.year!, d.date.month!, d.date.day!) == date)
    #expect(d.price == price)
}

@Test func candidatesFromWebReceipt() {
    let lines = ["Your Adobe free trial", "Trial ends: Nov 17, 2026", "Then US$22.99/mo", "월 14,900원"]
        .enumerated().map { OCRLine(text: $1, y: 1 - Double($0) * 0.1) }
    let c = TrialParser.candidates(lines)
    #expect(c.dates == [DateComponents(year: 2026, month: 11, day: 17)])
    #expect(c.prices == ["$22.99", "14,900원"])
}
