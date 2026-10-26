import Foundation
import SwiftData
import DaysLeftKit

/// 저장 전 편집 중인 값. 스크린샷·텍스트·프리셋·직접 입력이 모두 이 형태로 편집 화면에 들어온다.
struct Draft: Identifiable {
    /// 스크린샷에서 날짜를 확실히 읽지 못했을 때 편집 화면에 띄울 안내
    enum DateNote { case notFound, checkCandidates }

    let id = UUID()
    var serviceName = ""
    var kind: Subscription.Kind = .trial
    var cycle: Subscription.Cycle = .monthly
    var date = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
    /// 금액은 통화와 숫자 입력("13,900")을 따로 받고, 저장할 때 통화 서식("₩13,900")으로 합친다
    var currency = Price.defaultCurrency()
    var amountInput = ""
    /// 내가 결제하고 나눠 낼 때 내 몫. 통화는 금액과 같다
    var shareInput = ""
    var store: Subscription.Store = .web
    var nameCandidates: [String] = []
    var dateCandidates: [Date] = []
    var priceCandidates: [String] = []
    var existing: Subscription?
    var icon: String?
    var colorIndex: Int?
    var category: ServiceCategory?
    var dateNote: DateNote?

    init() {}

    /// 저장·미리보기용 금액 문구. 넣을 때는 읽은 원문("US$20.00", "1,500円")에서 통화와 숫자를 나눈다
    var priceText: String? {
        get { Price.text(input: amountInput, currency: currency) }
        set {
            let parsed = Price.parse(newValue ?? "")
            (currency, amountInput) = (parsed.currency, parsed.input)
        }
    }

    var shareText: String? {
        // 금액보다 작을 때만 나눠 내는 것으로 본다(금액을 지우거나 줄이면 내 몫은 저장하지 않는다)
        receivableText == nil ? nil : Price.text(input: shareInput, currency: currency)
    }

    var receivableText: String? {
        Price.remainder(amountInput, minus: shareInput, currency: currency)
    }

    init(_ subscription: Subscription) {
        serviceName = subscription.serviceName
        kind = subscription.kind
        cycle = subscription.cycle ?? .monthly
        date = subscription.date
        priceText = subscription.priceText
        shareInput = subscription.shareText.map { Price.parse($0).input } ?? ""
        store = subscription.store
        icon = subscription.icon
        colorIndex = subscription.colorIndex
        category = subscription.category
        existing = subscription
    }

    init?(_ detected: DetectedSubscription) {
        guard detected.kind != .expired, let date = Calendar.current.date(from: detected.date) else { return nil }
        serviceName = detected.service
        nameCandidates = detected.nameCandidates
        kind = detected.kind == .trial ? .trial : .renewal
        self.date = date
        priceText = detected.price
        cycle = detected.cycle ?? .monthly
        store = .appStore
    }

    /// 기존 구독이면 고치고, 새 구독이면 추가한다. 저장(context.save)은 호출하는 쪽에서 한다.
    @MainActor @discardableResult
    func save(in context: ModelContext) -> Subscription {
        let name = serviceName.trimmingCharacters(in: .whitespaces)
        let price = priceText
        let share = shareText
        let cycle = kind == .renewal ? cycle : nil
        if let s = existing {
            s.serviceName = name
            s.kind = kind
            s.cycle = cycle
            s.date = date
            s.priceText = price
            s.shareText = share
            s.store = store
            s.icon = icon
            s.colorIndex = colorIndex
            s.category = category
            return s
        }
        let s = Subscription(serviceName: name, kind: kind, cycle: cycle,
                             date: date, priceText: price, store: store, icon: icon, colorIndex: colorIndex)
        s.shareText = share
        s.category = category
        context.insert(s)
        return s
    }

    /// 가져온 초안. 항상 1개 이상.
    /// 1) 카드 정보가 없는 Apple 구독 화면 → 규칙 해석 결과 그대로
    /// 2) 그 밖의 화면 → 기기 안 모델로 구조화 (Apple Intelligence가 켜진 iOS 26+)
    /// 3) 모델을 못 쓰면 → 날짜·금액 후보 칩만 채운 초안
    @MainActor
    static func imported(from lines: [OCRLine]) async -> [Draft] {
        let card = TrialParser.isCardPayment(lines)
        let apple = TrialParser.parseAppleSubscriptions(lines).compactMap(Draft.init)
        if !apple.isEmpty && !card { return apple }

        let found = TrialParser.candidates(lines)
        var fallback = Draft()
        fallback.dateCandidates = found.dates.compactMap { Calendar.current.date(from: $0) }
        fallback.priceCandidates = found.prices
        // 날짜를 못 찾았으면 임의의 날짜로 채우지 않고 사용자가 고르게 한다(틀린 날짜로 알림이 잡히는 것을 막는다)
        if let first = fallback.dateCandidates.first {
            fallback.date = first
            fallback.dateNote = .checkCandidates
        } else {
            fallback.date = Calendar.current.startOfDay(for: .now)
            fallback.dateNote = .notFound
        }

        if #available(iOS 26.0, *), SubscriptionExtractor.isAvailable,
           let extracted = try? await SubscriptionExtractor.extract(from: lines),
           var draft = Draft(extracted) {
            draft.store = TrialParser.hasAppleMarker(lines) ? .appStore : .web
            draft.dateCandidates = fallback.dateCandidates
            draft.priceCandidates = fallback.priceCandidates
            return [draft]
        }

        // 날짜 줄 구조가 Apple 화면과 비슷한 웹 결제 화면은 규칙 해석 결과를 쓰되 결제 경로만 바로잡는다
        if !apple.isEmpty { return apple.map { var d = $0; d.store = .web; return d } }
        return [fallback]
    }

    @MainActor
    static func imported(fromText text: String) async -> [Draft] {
        await imported(from: OCRLine.lines(fromText: text))
    }
}
