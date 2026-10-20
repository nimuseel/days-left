import Foundation

public struct DetectedSubscription: Equatable, Sendable {
    public enum Kind: String, Sendable { case trial, renewal, expired }

    public let service: String
    public let kind: Kind
    /// 체험이면 유료 전환일, 갱신이면 갱신일, 만료면 만료·취소일
    public let date: DateComponents
    public let price: String?
    public var cycle: Subscription.Cycle? = nil
    /// 서비스명을 확실히 모를 때 확인 화면에서 고를 후보(위에서부터, 최대 3개)
    public var nameCandidates: [String] = []
}

/// OCR 줄에서 구독 정보를 읽는다.
/// Apple 설정 › 구독 화면(목록·상세)은 `parseAppleSubscriptions`, 그 밖의 화면은 `candidates`로 후보만 뽑는다.
public enum TrialParser {
    // 목록 항목은 제목·부제·날짜가 같은 x에서 시작한다. 그 열에서 날짜 두 줄 위가 서비스명이다.
    static let columnTolerance = 0.03

    static let freeMarkers = ["무료", "無料", "free", "trial"]
    static let expiredMarkers = ["expired", "expires", "취소일", "만료", "終了", "期限"]
    static let cancelMarkers = ["cancel", "취소", "キャンセル"]

    public static func parseAppleSubscriptions(_ lines: [OCRLine], now: Date = .now) -> [DetectedSubscription] {
        let lines = fixingCurrency(lines).sorted { $0.top > $1.top }
        var results: [DetectedSubscription] = []
        var consumed: Set<Int> = []

        // 상세 화면의 체험: "6개월 동안 무료" / "1か月無料" 아래 첫 날짜가 유료 전환일.
        // 첫 날짜보다 아래의 "무료 체험"·"Try It Free"는 Apple One 같은 권유 카드의 버튼이라 보지 않는다
        let firstDate = lines.firstIndex { date(in: $0.text, now: now) != nil } ?? lines.endIndex
        if let free = lines[..<firstDate].firstIndex(where: { line in freeMarkers.contains { line.text.localizedCaseInsensitiveContains($0) } }),
           firstDate < lines.endIndex,
           let day = date(in: lines[firstDate].text, now: now),
           let name = serviceName(above: free, in: lines, now: now) {
            results.append(.init(service: name.service, kind: .trial, date: day,
                                 price: price(nearest: lines[firstDate], in: lines), nameCandidates: name.candidates))
            consumed.insert(firstDate)
        }

        // 목록·상세 화면: 날짜가 있는 줄마다 항목 하나. 금액은 제목과 날짜 사이 줄에 있다.
        // 상세 화면의 "구독 취소" 버튼 아래 안내문("취소해도 11월 16일까지…")은 같은 날짜를 되풀이하므로 보지 않는다
        let cancelButton = lines.firstIndex { line in
            cancelMarkers.contains { line.text.localizedCaseInsensitiveContains($0) } && date(in: line.text, now: now) == nil
        } ?? lines.endIndex
        for (i, line) in lines[..<cancelButton].enumerated() where !consumed.contains(i) {
            guard let day = date(in: line.text, now: now), let name = serviceName(above: i, in: lines, now: now) else { continue }
            let expired = expiredMarkers.contains { line.text.localizedCaseInsensitiveContains($0) }
            results.append(.init(service: name.service, kind: expired ? .expired : .renewal, date: day,
                                 price: lines[name.start...i].lazy.compactMap { price(in: $0.text) }.first,
                                 nameCandidates: name.candidates))
        }
        return results
    }

    /// 형식을 모르는 화면용: 사용자가 고를 날짜·금액 후보
    public static func candidates(_ lines: [OCRLine], now: Date = .now) -> (dates: [DateComponents], prices: [String]) {
        let text = fixingCurrency(lines).sorted { $0.top > $1.top }.map(\.text)
        return (text.compactMap { date(in: $0, now: now) }, text.compactMap(price(in:)))
    }

    /// 화면에 카드·PayPal 결제 정보가 보이면 웹·카드 결제로 본다.
    /// Apple 영수증 메일에도 카드가 찍히므로 Apple 표시가 같이 있으면 제외한다.
    public static func isCardPayment(_ lines: [OCRLine]) -> Bool {
        if hasAppleMarker(lines) { return false }
        let text = lines.map(\.text).joined(separator: "\n")
        let brands = ["visa", "mastercard", "master card", "american express", "amex", "jcb", "discover", "unionpay",
                      "paypal", "카드", "クレジット", "デビット"]
        return text.contains(/[•●*xX·]{2,}\s?-?\s?\d{4}/)
            || brands.contains { text.localizedCaseInsensitiveContains($0) }
    }

    public static func hasAppleMarker(_ lines: [OCRLine]) -> Bool {
        let apple = ["App Store", "Apple 계정", "Apple ID", "Apple Account", "Apple Media Services", "apps.apple.com"]
        return lines.contains { line in apple.contains { line.text.localizedCaseInsensitiveContains($0) } }
    }

    /// 모델이 뽑은 값을 원문과 대조한다. 날짜는 원문에 있는 날짜여야 하고, 금액은 원문의 표기로 바꾸며,
    /// 원문에 없는 서비스명은 비운다(사용자가 확인 화면에서 입력).
    static func accept(service: String, isTrial: Bool, date: String, price: String, cycle: Subscription.Cycle?,
                       lines: [OCRLine], now: Date) -> DetectedSubscription? {
        let found = candidates(lines, now: now)
        guard let day = Self.date(in: date, now: now), found.dates.contains(day) else { return nil }

        let digits = { (s: String) in s.filter(\.isNumber) }
        let modelPrice = Self.price(in: price).map(digits)
        let matchedPrice = found.prices.first { digits($0) == modelPrice }

        let text = lines.map(\.text).joined(separator: "\n")
        let service = service.trimmingCharacters(in: .whitespacesAndNewlines)
        return DetectedSubscription(service: text.localizedCaseInsensitiveContains(service) ? service : "",
                                    kind: isTrial ? .trial : .renewal, date: day, price: matchedPrice, cycle: cycle)
    }

    // MARK: - 줄 구조

    /// 날짜(또는 체험 표시) 줄 위, 앞 항목의 날짜 줄 아래에서 서비스명을 고른다.
    /// 1) 알려진 서비스(프리셋·별칭, "iCloud+" → iCloud)와 맞는 줄 2) 목록처럼 같은 열에서 두 줄 위 3) 모르면 빈 이름.
    /// 후보는 확인 화면의 칩으로 쓴다. 고를 줄이 하나도 없으면 nil(항목이 아님)
    static func serviceName(above index: Int, in lines: [OCRLine], now: Date)
        -> (service: String, candidates: [String], start: Int)? {
        let start = lines.indices[..<index].last { date(in: lines[$0].text, now: now) != nil }.map { $0 + 1 } ?? 0
        // 상태 막대(시각과 같은 줄의 배터리·신호 글자)는 서비스명 후보에서 뺀다
        let clock = lines.first { $0.text.contains(/^\d{1,2}:\d{2}/) }
        let nearby = lines[start..<index].filter { line in
            (clock.map { abs(line.top - $0.top) > 0.02 } ?? true) && line.text.contains(/\p{L}/) && price(in: line.text) == nil
        }
        guard !nearby.isEmpty else { return nil }

        let column = lines.indices[..<index].filter { abs(lines[$0].x - lines[index].x) < columnTolerance }
        let byColumn = column.count >= 2 && column[column.count - 2] >= start ? lines[column[column.count - 2]] : nil
        let chosen = nearby.first { Presets.presetName(for: $0.text) != nil } ?? byColumn
        // 후보는 고른 줄(없으면 날짜 줄)에 가까운 순서. 화면 제목("구독") 같은 먼 줄은 뒤로 밀린다
        let anchor = (chosen ?? lines[index]).top
        let candidates = ([chosen].compactMap { $0 } + nearby.filter { $0.text != chosen?.text }.sorted { abs($0.top - anchor) < abs($1.top - anchor) })
            .map { $0.text.trimmingCharacters(in: .whitespaces) }
        var seen: Set<String> = []
        let unique = candidates.filter { seen.insert($0).inserted }
        let service = chosen?.text.trimmingCharacters(in: .whitespaces) ?? ""
        let first = chosen.flatMap { c in lines[start..<index].firstIndex { $0.text == c.text } }
        return (service, Array(unique.prefix(3)), first ?? start)
    }

    static func price(nearest line: OCRLine, in lines: [OCRLine]) -> String? {
        lines.compactMap { other in price(in: other.text).map { ($0, abs(other.top - line.top)) } }
            .min { $0.1 < $1.1 }?.0
    }

    // MARK: - 날짜·금액

    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    /// 연도가 없는 날짜("Nov 17", "11월 17일")는 `now`에 가장 가까운 해로 정한다.
    static func date(in text: String, now: Date) -> DateComponents? {
        func n(_ s: Substring) -> Int { Int(s)! }
        func month(_ s: Substring) -> Int? { months.firstIndex(of: String(s.prefix(3)).lowercased()).map { $0 + 1 } }

        if let m = text.firstMatch(of: /(\d{4})\s*[.년年\/-]\s*(\d{1,2})\s*[.월月\/-]\s*(\d{1,2})/) {
            return day(n(m.1), n(m.2), n(m.3))
        }
        if let m = text.firstMatch(of: /([A-Za-z]{3,9})\.?\s+(\d{1,2}),?\s+(\d{4})/), let mo = month(m.1) {
            return day(n(m.3), mo, n(m.2))
        }
        if let m = text.firstMatch(of: /(\d{1,2})\s+([A-Za-z]{3,9})\.?,?\s+(\d{4})/), let mo = month(m.2) {
            return day(n(m.3), mo, n(m.1))
        }
        if let m = text.firstMatch(of: /(\d{1,2})\s*[월月]\s*(\d{1,2})\s*[일日]/) {
            return nearestYear(month: n(m.1), day: n(m.2), now: now)
        }
        if let m = text.firstMatch(of: /([A-Za-z]{3,9})\.?\s+(\d{1,2})\b(?!:)/), let mo = month(m.1) {
            return nearestYear(month: mo, day: n(m.2), now: now)
        }
        if let m = text.firstMatch(of: /\b(\d{1,2})\s+([A-Za-z]{3,9})\b/), let mo = month(m.2) {
            return nearestYear(month: mo, day: n(m.1), now: now)
        }
        return nil
    }

    static func day(_ year: Int, _ month: Int, _ day: Int) -> DateComponents? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        return DateComponents(year: year, month: month, day: day)
    }

    static func nearestYear(month: Int, day: Int, now: Date) -> DateComponents? {
        let calendar = Calendar(identifier: .gregorian)
        let year = calendar.component(.year, from: now)
        return (year - 1...year + 1)
            .compactMap { y in Self.day(y, month, day).flatMap { c in calendar.date(from: c).map { (c, abs($0.timeIntervalSince(now))) } } }
            .min { $0.1 < $1.1 }?.0
    }

    /// 한국어·일본어 글꼴에서 ₩·¥가 백슬래시 모양이라 OCR이 "\\1,100"으로 읽는다. 화면 언어로 기호를 되돌린다
    static func fixingCurrency(_ lines: [OCRLine]) -> [OCRLine] {
        let symbol = lines.contains { $0.text.contains(/\p{Hangul}/) } ? "₩" : "¥"
        return lines.map { line in
            OCRLine(text: line.text.replacing(/\\(?=\s?\d)/, with: symbol), confidence: line.confidence,
                    x: line.x, y: line.y, width: line.width, height: line.height)
        }
    }

    static func price(in text: String) -> String? {
        if let m = text.firstMatch(of: /[₩¥$€£]\s?\d[\d,.]*/) { return String(m.0) }
        if let m = text.firstMatch(of: /\d[\d,.]*\s?(원|円)/) { return String(m.0) }
        return nil
    }
}
